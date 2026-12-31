"""
Packaged food by barcode.

Order: the caller's own food saved with that barcode, our saved copy of an earlier lookup, then Open
Food Facts (public database, ODbL: the app names it as the source). Lookups carry only the barcode,
never anything about the person. Copies live in `barcode_products`, apart from our own food catalog.
"""
from __future__ import annotations

import logging
import re
from datetime import datetime, timedelta, timezone
from typing import Any, Optional
from urllib.parse import urlparse

import httpx
from fastapi import HTTPException
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.food_visuals import food_emoji
from app.models.personal import BarcodeProduct, PersonalFoodItem

logger = logging.getLogger(__name__)

SOURCE = "Open Food Facts"
_FIELDS = "product_name,product_name_en,brands,serving_size,serving_quantity,image_front_small_url,nutriments"
_FRESH_FOR = timedelta(days=90)
_MISSING_FOR = timedelta(days=3)  # products get added, so an unknown code is worth another try soon

_client_for_tests: Optional[httpx.Client] = None


def set_client_for_tests(client: Optional[httpx.Client]) -> None:
    global _client_for_tests
    _client_for_tests = client


def valid_barcode(code: str) -> bool:
    """EAN-8, UPC-A, EAN-13 or GTIN-14 with a correct check digit."""
    if not re.fullmatch(r"\d{8}|\d{12,14}", code):
        return False
    digits = [int(c) for c in code]
    total = sum(d * (3 if i % 2 == 0 else 1) for i, d in enumerate(reversed(digits[:-1])))
    return (10 - total % 10) % 10 == digits[-1]


def _number(value: Any) -> Optional[float]:
    try:
        n = float(value)
    except (TypeError, ValueError):
        return None
    return n if 0 <= n < 100_000 else None


def _fetch(code: str) -> Optional[dict[str, Any]]:
    """The product, None if the database doesn't have it. 503 when it can't be reached."""
    url = f"{settings.OPEN_FOOD_FACTS_URL.rstrip('/')}/api/v2/product/{code}"
    kw = {"params": {"fields": _FIELDS}, "headers": {"User-Agent": settings.OPEN_FOOD_FACTS_USER_AGENT}}
    try:
        if _client_for_tests is not None:
            resp = _client_for_tests.get(url, **kw)
        else:
            resp = httpx.get(url, timeout=8.0, follow_redirects=True, **kw)
        if resp.status_code == 404:
            return None
        resp.raise_for_status()
        data = resp.json()
    except (httpx.HTTPError, ValueError) as exc:
        logger.warning("Barcode lookup failed: %s", type(exc).__name__)
        raise HTTPException(status_code=503, detail="The barcode database isn't answering. Try again, or type the calories in.") from None
    product = data.get("product") if isinstance(data, dict) and data.get("status") == 1 else None
    return product if isinstance(product, dict) else None


def _parse(product: dict[str, Any]) -> Optional[dict[str, Any]]:
    """Values per 100 g plus one serving; None when there are no calories to log."""
    n = product.get("nutriments") if isinstance(product.get("nutriments"), dict) else {}
    kcal = _number(n.get("energy-kcal_100g"))
    if kcal is None:
        kj = _number(n.get("energy_100g"))
        kcal = kj / 4.184 if kj is not None else None
    title = str(product.get("product_name") or product.get("product_name_en") or "").strip()
    if kcal is None or kcal > 1000 or not title:
        return None
    brand = str(product.get("brands") or "").split(",")[0].strip()
    name = title if not brand or brand.lower() in title.lower() else f"{brand} {title}"
    grams = _number(product.get("serving_quantity"))
    if not grams or grams > 2000:
        grams, label = 100.0, "100 g"
    else:
        label = str(product.get("serving_size") or "").strip() or f"{grams:g} g"
    image = str(product.get("image_front_small_url") or "")
    parsed = urlparse(image)
    if parsed.scheme != "https" or not (parsed.hostname or "").endswith(".openfoodfacts.org"):
        image = ""
    return {
        "name": name[:160], "serving_label": label[:80], "serving_grams": round(grams, 1), "image_url": image[:500] or None,
        "kcal_100g": round(kcal, 1),
        **{f"{ours}_100g": round(min(_number(n.get(f"{theirs}_100g")) or 0.0, 100.0), 1)
           for ours, theirs in (("protein", "proteins"), ("carbs", "carbohydrates"), ("fat", "fat"), ("fiber", "fiber"))},
    }


def _out(row: BarcodeProduct) -> dict[str, Any]:
    k = (row.serving_grams or 100.0) / 100.0
    return {
        "id": None, "user_id": None, "is_custom": False, "barcode": row.barcode,
        "name": row.name, "region": "international", "category": "packaged",
        "serving_label": row.serving_label, "serving_grams": row.serving_grams, "unit_type": "serving",
        "calories": round(row.kcal_100g * k, 1), "protein_g": round(row.protein_100g * k, 1),
        "carbs_g": round(row.carbs_100g * k, 1), "fat_g": round(row.fat_100g * k, 1), "fiber_g": round(row.fiber_100g * k, 1),
        "source": SOURCE, "is_estimated": False, "emoji": food_emoji(row.name, "snack"),
        "image_data": None, "image_url": row.image_url,
    }


def lookup(db: Session, user_id: str, code: str) -> PersonalFoodItem | dict[str, Any]:
    """The caller's own food for this barcode, or the public product. 404 when nobody knows it."""
    if not valid_barcode(code):
        raise HTTPException(status_code=422, detail="That isn't a valid barcode. Check the digits under the bars.")
    own = (
        db.query(PersonalFoodItem)
        .filter(PersonalFoodItem.user_id == user_id, PersonalFoodItem.barcode == code, PersonalFoodItem.is_archived.is_(False))
        .order_by(PersonalFoodItem.created_at.desc())
        .first()
    )
    if own:
        return own

    unknown = HTTPException(status_code=404, detail="We don't have this product yet. Copy the values from its label once and we'll remember it.")
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    row = db.query(BarcodeProduct).filter(BarcodeProduct.barcode == code).first()
    if row and now - row.fetched_at < (_FRESH_FOR if row.found else _MISSING_FOR):
        if row.found:
            return _out(row)
        raise unknown
    try:
        product = _fetch(code)
    except HTTPException:
        if row and row.found:
            return _out(row)  # an older copy beats no answer
        raise
    values = _parse(product) if product else None
    if row is None:
        row = BarcodeProduct(barcode=code)
        db.add(row)
    row.fetched_at = now
    if values:
        row.found = True
        for key, value in values.items():
            setattr(row, key, value)
    elif not row.name:
        row.found = False
    try:
        db.commit()
    except IntegrityError:  # someone else scanned the same product at the same moment
        db.rollback()
        row = db.query(BarcodeProduct).filter(BarcodeProduct.barcode == code).one()
    if not row.found:
        raise unknown
    return _out(row)
