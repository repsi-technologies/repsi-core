"""Amounts people recognise ("medium katori", "2 idlis", "palm-size piece") instead of grams alone.

Each choice says how many catalogue servings it is, so calories follow from the food's own numbers.
Katori sizes are the common steel ones, filled: about 100, 150 and 250 ml.
"""
import re
from typing import Any, Optional

_COUNT = re.compile(r"^(\d+)\s+(?:(?:large|medium|small)\s+(?=[a-z]))?([a-z]+(?: white)?)")
_SIZE_WORDS = {"large", "medium", "small", "piece", "pieces"}
_CONTAINERS = {"cup", "glass", "plate", "bowl", "leaf", "thali", "serving", "tsp", "tbsp", "portion", "pint", "can", "coconut", "jar"}
_WHOLE = {"pint", "can", "coconut", "jar"}  # sold as one: half, one or two
_DRINKS = ("coffee", "tea", "chai")
# "2 idlis" reads better than "2 pieces".
_NAMED = {"idli", "vada", "appam", "chapati", "roti", "paratha", "parotta", "naan", "samosa", "puri", "apple", "banana",
          "orange", "guava", "kiwi", "pear", "uthappam", "thepla", "omelette"}


def _choice(label: str, unit: str, count: float, shape: str, size: float, grams: float, serving: float, ml: bool = False) -> dict[str, Any]:
    return {
        "label": label,
        "unit": unit,  # what the diary shows after the number: "2 idlis", "1 medium katori"
        "count": count,
        "shape": shape,  # katori | piece | plate | glass | cup | spoon | palm: the drawing the app shows
        "size": size,  # how big to draw it, 0..1
        "grams": round(grams, 1),
        "liquid": ml,
        "servings": round(grams / serving, 4),
    }


def _plural(noun: str) -> str:
    return f"{noun}es" if noun.endswith(("ch", "sh", "x")) else f"{noun}s"


def _counts(counts: tuple[float, ...], noun: str, shape: str, one: float, serving: float, ml: bool = False) -> list[dict[str, Any]]:
    return [
        _choice("Half " + noun if n == 0.5 else f"{n:g} {noun if n == 1 else _plural(noun)}",
                noun if n <= 1 else _plural(noun), n, shape, 0.6 if shape == "piece" else 0.5 + 0.25 * min(n, 2), one * n, serving, ml)
        for n in counts
    ]


def _pieces(food: dict[str, Any], count: int, noun: str) -> list[dict[str, Any]]:
    grams = food["serving_grams"]
    one = grams / count
    if noun in _SIZE_WORDS:
        dish = food["name"].split("(")[0].split("/")[0].strip().lower().split(" ")[-1]
        noun = dish if dish in _NAMED else "piece"
    elif noun.endswith("s") and count > 1:
        noun = noun[:-1]
    # Small things go by the handful (10 almonds: 5, 10, 15, 20); of big ones people also eat half.
    counts = (5, 10, 15, 20) if count >= 10 or one < 3 else (2, 4, 6, 8) if count >= 5 else (0.5, 1, 2, 3) if one >= 90 else (1, 2, 3, 4)
    return _counts(counts, noun, "piece", one, grams)


def portions_for(food: dict[str, Any]) -> list[dict[str, Any]]:
    """[food] needs name, category, serving_label, serving_grams and unit_type."""
    grams = float(food["serving_grams"] or 0)
    if grams <= 0:
        return []
    label, kind = food["serving_label"].strip().lower(), food["unit_type"]
    ml = "ml" in label and "+" not in label
    found = _COUNT.match(label)
    count, noun = (int(found.group(1)), found.group(2)) if found else (0, "")
    count = max(count, 1)

    def sizes(unit: str, *amounts: tuple[str, float, float]) -> list[dict[str, Any]]:
        return [_choice(f"{n} {unit}", f"{n.lower()} {unit}", 1, unit, draw, g, grams, ml) for n, g, draw in amounts]

    if noun in ("tsp", "tbsp"):
        spoon = grams / count * (3 if noun == "tsp" else 1)  # weight of a tablespoon of this food
        return [_choice(n, u, c, "spoon", d, spoon * f, grams) for n, u, c, d, f in (
            ("1 tsp", "tsp", 1, .45, 1 / 3), ("2 tsp", "tsp", 2, .6, 2 / 3), ("1 tbsp", "tbsp", 1, .75, 1), ("2 tbsp", "tbsp", 2, 1, 2))]
    if "+" not in label:
        if noun in _WHOLE:
            return _counts((0.5, 1, 2), noun, "glass", grams / count, grams, ml)
        if noun and noun not in _CONTAINERS and "portion" not in label:
            return _pieces(food, count, noun)
        if kind == "ml" or (kind == "cup" and food["category"] == "beverage"):
            if any(w in food["name"].lower() for w in _DRINKS):
                return sizes("cup", ("Small", 100, .55), ("Medium", 150, .75), ("Large", 250, 1))
            return sizes("glass", ("Small", 150, .55), ("Medium", 250, .78), ("Large", 350, 1))
        # Fresh cheese, chicken or fish by weight: the palm is the usual measure.
        if label.startswith("100g") and food["category"] == "protein":
            return [_choice("Half a palm", "half palm", 1, "palm", .55, 50, grams), _choice("Palm size", "palm-size piece", 1, "palm", .75, 100, grams),
                    _choice("Whole hand", "hand-size piece", 1, "palm", 1, 150, grams)]
        if noun == "cup" or label.startswith("1/2 cup") or "yogurt" in food["name"].lower():
            return sizes("katori", ("Small", 100, .55), ("Medium", 150, .75), ("Large", 250, 1))
    # Mixed plates, dry packs and anything else: parts of the usual portion.
    unit = "bowl" if noun == "bowl" else "plate" if noun in ("plate", "thali", "leaf") or ("+" in label and "ml" not in label) else "portion"
    shape = "katori" if unit == "bowl" else "plate"
    return [_choice(f"Half {unit}", unit, .5, shape, .6, grams * .5, grams), _choice(f"1 {unit}", unit, 1, shape, .8, grams, grams),
            _choice(f"Big {unit}", f"big {unit}", 1, shape, 1, grams * 1.5, grams)]


def adds_cooking_fat(name: Optional[str], category: Optional[str]) -> bool:
    """Home cooking where the oil or ghee can't be seen in a photo."""
    n = (name or "").lower()
    if category in ("fruit", "beverage", "dessert", "sweet", "fat"):
        return False
    return not any(w in n for w in ("raw", "boiled", "steamed", "curd", "salad", "bread", "oats", "whey", "milk"))
