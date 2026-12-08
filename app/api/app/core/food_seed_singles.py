"""
Third wave of the curated food catalog (2026-12): single pieces, so people can log exactly what
they ate ("1 idiyappam", "1 gulab jamun", "1 momo") instead of a plate or 100 g.

Values are per one piece, scaled from the plate/serving rows in `food_seed.py` and
`food_seed_more.py` (IFCT-2017 / ICMR-NIN and USDA FoodData Central reference recipes). Fried and
home-made items are flagged `is_estimated=True`. Same row layout as `food_seed_more`.
"""

_ROWS: list[tuple] = [
    # ── South Indian tiffin, one at a time ──
    ("mini-idli-1pc", "Mini Idli (Button Idli)", "tamil_nadu", "breakfast", "1 piece (15g)", 15, "piece", 20, 0.6, 4.0, 0.1, 0.2),
    ("idiyappam-1pc", "Idiyappam (1 piece)", "kerala", "breakfast", "1 piece (40g)", 40, "piece", 62, 1.1, 13.5, 0.3, 0.5),
    ("set-dosa-1pc", "Set Dosa (1 piece)", "south_indian", "breakfast", "1 dosa (75g)", 75, "piece", 130, 3.0, 23.0, 2.8, 1.0),
    ("neer-dosa-1pc", "Neer Dosa (1 piece)", "south_indian", "breakfast", "1 dosa (60g)", 60, "piece", 90, 1.5, 18.0, 1.3, 0.4),
    ("kal-dosa-1pc", "Kal Dosa (1 piece)", "tamil_nadu", "breakfast", "1 dosa (80g)", 80, "piece", 135, 3.1, 24.0, 2.8, 1.1),
    ("paniyaram-1pc", "Kuzhi Paniyaram (1 piece)", "tamil_nadu", "breakfast", "1 piece (30g)", 30, "piece", 52, 1.2, 8.0, 1.8, 0.4),
    ("kozhukattai-1pc", "Kozhukattai / Modak (1 piece)", "tamil_nadu", "snack", "1 piece (50g)", 50, "piece", 95, 1.6, 17.0, 2.4, 1.0),
    ("unniyappam-1pc", "Unniyappam (1 piece)", "kerala", "snack", "1 piece (25g)", 25, "piece", 85, 1.0, 12.0, 3.8, 0.5),
    ("puri-1pc", "Puri / Poori (1 piece)", "north_indian", "bread", "1 puri (25g)", 25, "piece", 100, 1.8, 12.0, 5.0, 1.0),
    ("bhatura-1pc", "Bhatura (1 piece)", "north_indian", "bread", "1 piece (80g)", 80, "piece", 290, 6.0, 35.0, 14.0, 1.2),
    ("phulka-ghee-1pc", "Chapati with Ghee (1 piece)", "north_indian", "bread", "1 piece (40g)", 40, "piece", 135, 3.1, 18.5, 5.4, 2.6),
    ("butter-naan-1pc", "Butter Naan (1 piece)", "north_indian", "bread", "1 piece (100g)", 100, "piece", 330, 8.5, 50.0, 10.5, 2.0),
    ("garlic-naan-1pc", "Garlic Naan (1 piece)", "north_indian", "bread", "1 piece (100g)", 100, "piece", 315, 8.5, 50.0, 9.0, 2.0),
    ("bajji-1pc", "Bajji (1 piece)", "tamil_nadu", "snack", "1 piece (30g)", 30, "piece", 83, 1.5, 8.3, 5.0, 0.8),
    ("murukku-1pc", "Murukku (1 piece)", "tamil_nadu", "snack", "1 piece (10g)", 10, "piece", 53, 0.9, 5.7, 3.0, 0.3),
    ("pakora-1pc", "Pakora (1 piece)", "north_indian", "snack", "1 piece (20g)", 20, "piece", 55, 1.2, 5.0, 3.4, 0.6),
    ("dhokla-1pc", "Khaman Dhokla (1 piece)", "north_indian", "snack", "1 piece (40g)", 40, "piece", 64, 2.8, 9.5, 1.8, 0.8),
    ("pani-puri-1pc", "Pani Puri (1 piece)", "north_indian", "snack", "1 piece (20g)", 20, "piece", 36, 0.7, 5.5, 1.3, 0.4),
    ("momo-veg-1pc", "Veg Momo (1 piece)", "chinese", "snack", "1 piece (25g)", 25, "piece", 40, 1.0, 6.5, 1.0, 0.5),
    ("momo-chicken-1pc", "Chicken Momo (1 piece)", "chinese", "snack", "1 piece (30g)", 30, "piece", 50, 3.5, 5.5, 1.5, 0.3),
    # ── Sweets, one at a time ──
    ("gulab-jamun-1pc", "Gulab Jamun (1 piece)", "north_indian", "sweet", "1 piece (40g)", 40, "piece", 150, 2.0, 20.0, 7.0, 0.2),
    ("rasgulla-1pc", "Rasgulla (1 piece)", "north_indian", "sweet", "1 piece (50g)", 50, "piece", 106, 2.2, 20.0, 1.6, 0.0),
    ("jalebi-1pc", "Jalebi (1 piece)", "north_indian", "sweet", "1 piece (30g)", 30, "piece", 120, 0.8, 18.0, 5.0, 0.1),
    ("motichoor-ladoo-1pc", "Motichoor Ladoo (1 piece)", "north_indian", "sweet", "1 piece (40g)", 40, "piece", 175, 2.5, 24.0, 8.0, 0.5),
    ("rava-ladoo-1pc", "Rava Ladoo (1 piece)", "south_indian", "sweet", "1 piece (35g)", 35, "piece", 150, 2.0, 20.0, 7.0, 0.5),
    ("kaju-katli-1pc", "Kaju Katli (1 piece)", "north_indian", "sweet", "1 piece (15g)", 15, "piece", 65, 1.4, 8.0, 3.3, 0.2),
    ("cookie-1pc", "Chocolate Chip Cookie (1 piece)", "international", "sweet", "1 cookie (16g)", 16, "piece", 78, 0.9, 10.0, 3.8, 0.4, "USDA Estimate"),
    ("marie-biscuit-1pc", "Marie Biscuit (1 piece)", "indian", "snack", "1 biscuit (7g)", 7, "piece", 31, 0.5, 5.3, 0.9, 0.1, "Label Average"),
    # ── Eggs, bread, small extras ──
    ("fried-egg-1pc", "Fried Egg (1 egg)", "international", "protein", "1 egg (55g)", 55, "piece", 92, 6.3, 0.4, 7.0, 0.0, "USDA Estimate"),
    ("omelette-1egg", "1-Egg Omelette", "international", "breakfast", "1 egg (65g)", 65, "piece", 110, 6.8, 1.5, 8.5, 0.3),
    ("half-boil-egg-1pc", "Half Boiled Egg (1 egg)", "tamil_nadu", "protein", "1 egg (50g)", 50, "piece", 78, 6.3, 0.6, 5.3, 0.0, "USDA Estimate", False),
    ("bread-slice-white", "White Bread (1 slice)", "international", "bread", "1 slice (30g)", 30, "piece", 80, 2.5, 15.0, 1.0, 0.8, "Label Average", False),
    ("bread-slice-brown", "Brown Bread (1 slice)", "international", "bread", "1 slice (30g)", 30, "piece", 75, 3.0, 13.5, 1.0, 1.8, "Label Average", False),
    ("cheese-slice-1pc", "Cheese Slice (1 slice)", "international", "protein", "1 slice (20g)", 20, "piece", 62, 3.8, 1.3, 4.6, 0.0, "Label Average", False),
    ("butter-1tsp", "Butter (1 tsp)", "indian", "snack", "1 tsp (5g)", 5, "tbsp", 36, 0.0, 0.0, 4.0, 0.0, "USDA Estimate", False),
    ("chicken-drumstick-1pc", "Chicken Drumstick (Grilled, 1 piece)", "international", "protein", "1 piece (75g cooked)", 75, "piece", 130, 18.0, 0.0, 6.2, 0.0, "USDA Estimate"),
    ("boiled-potato-1pc", "Boiled Potato (1 medium)", "indian", "vegetable", "1 medium (150g)", 150, "piece", 130, 2.9, 30.0, 0.2, 2.6, "USDA Estimate", False),
    # ── Fruit and nuts, one at a time ──
    ("date-1pc", "Date (1 piece)", "indian", "fruit", "1 date (8g)", 8, "piece", 23, 0.2, 6.0, 0.0, 0.6, "USDA Estimate", False),
    ("almond-1pc", "Almond (1 piece)", "international", "snack", "1 almond (1.2g)", 1.2, "piece", 7, 0.25, 0.26, 0.6, 0.15, "USDA Estimate", False),
    ("cashew-1pc", "Cashew (1 piece)", "indian", "snack", "1 cashew (1.5g)", 1.5, "piece", 8.5, 0.3, 0.5, 0.7, 0.05, "USDA Estimate", False),
    ("kiwi-1pc", "Kiwi (1 piece)", "international", "fruit", "1 medium (70g)", 70, "piece", 42, 0.8, 10.0, 0.4, 2.1, "USDA Estimate", False),
    ("pear-1pc", "Pear (1 medium)", "international", "fruit", "1 medium (178g)", 178, "piece", 101, 0.6, 27.0, 0.2, 5.5, "USDA Estimate", False),
    ("sapota-1pc", "Sapota / Chikoo (1 small)", "indian", "fruit", "1 small (70g)", 70, "piece", 58, 0.3, 14.0, 0.8, 3.7, "USDA Estimate", False),
]


def single_foods(make) -> list[dict]:
    """Rows as catalog dicts built with `food_seed._f`."""
    out = []
    for row in _ROWS:
        base, extra = row[:12], row[12:]
        kwargs = {}
        if len(extra) >= 1:
            kwargs["source"] = extra[0]
        if len(extra) >= 2:
            kwargs["is_estimated"] = extra[1]
        out.append(make(*base, **kwargs))
    return out
