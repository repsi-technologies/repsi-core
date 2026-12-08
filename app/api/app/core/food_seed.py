"""
Curated personal food catalog prioritizing South Indian (Tamil Nadu & Kerala),
North Indian, and common whole/fitness foods.

Nutritional values are grounded in IFCT-2017 / ICMR-NIN Indian Food Composition
Tables and USDA FoodData Central standard portions. Composite home-cooked items
are clearly flagged `is_estimated=True` because oil, ghee, and portion sizes vary.
Inserted idempotently by `slug`.
"""
from sqlalchemy.orm import Session

from app.models.personal import PersonalFoodItem


def _f(
    slug: str,
    name: str,
    region: str,
    category: str,
    serving_label: str,
    serving_grams: float,
    unit_type: str,
    calories: float,
    protein_g: float,
    carbs_g: float,
    fat_g: float,
    fiber_g: float = 0.0,
    source: str = "IFCT-2017 / NIN Estimate",
    is_estimated: bool = True,
) -> dict:
    return {
        "slug": slug,
        "name": name,
        "region": region,
        "category": category,
        "serving_label": serving_label,
        "serving_grams": serving_grams,
        "unit_type": unit_type,
        "calories": calories,
        "protein_g": protein_g,
        "carbs_g": carbs_g,
        "fat_g": fat_g,
        "fiber_g": fiber_g,
        "source": source,
        "is_estimated": is_estimated,
    }


CURATED_FOODS: list[dict] = [
    # ── Tamil Nadu & South Indian Breakfast & Staples ──
    _f("idli-1pc", "Idli (Steamed)", "tamil_nadu", "breakfast", "1 piece (60g)", 60, "piece", 78, 2.2, 16.0, 0.4, 0.8),
    _f("idli-2-sambar", "2 Idlis with Sambar", "tamil_nadu", "breakfast", "1 plate (2 idlis + 150ml sambar)", 270, "serving", 245, 7.5, 45.0, 3.2, 4.2),
    _f("rava-idli-1pc", "Rava Idli", "south_indian", "breakfast", "1 piece (80g)", 80, "piece", 132, 3.4, 21.0, 3.6, 1.2),
    _f("plain-dosa-1pc", "Plain Dosa", "tamil_nadu", "breakfast", "1 dosa (90g)", 90, "piece", 168, 3.9, 29.0, 3.8, 1.4),
    _f("masala-dosa-1pc", "Masala Dosa", "south_indian", "breakfast", "1 dosa (180g)", 180, "piece", 345, 7.2, 52.0, 11.5, 3.8),
    _f("ghee-roast-dosa", "Ghee Roast Dosa", "tamil_nadu", "breakfast", "1 dosa (110g)", 110, "piece", 265, 4.0, 31.0, 13.5, 1.4),
    _f("rava-dosa-1pc", "Rava Dosa", "south_indian", "breakfast", "1 dosa (110g)", 110, "piece", 230, 4.5, 34.0, 8.2, 1.6),
    _f("pesarattu-1pc", "Pesarattu (Green Gram Dosa)", "south_indian", "breakfast", "1 dosa (110g)", 110, "piece", 175, 8.5, 25.0, 4.2, 4.5),
    _f("adai-dosa-1pc", "Adai Dosa (Multi-Lentil)", "tamil_nadu", "breakfast", "1 dosa (120g)", 120, "piece", 215, 9.2, 30.0, 6.0, 4.8),
    _f("ven-pongal-cup", "Ven Pongal", "tamil_nadu", "breakfast", "1 cup (200g)", 200, "cup", 310, 7.8, 42.0, 12.0, 2.2),
    _f("rava-upma-cup", "Rava Upma", "south_indian", "breakfast", "1 cup (180g)", 180, "cup", 235, 5.4, 36.0, 7.5, 2.5),
    _f("medu-vada-1pc", "Medu Vada", "south_indian", "snack", "1 piece (45g)", 45, "piece", 138, 3.8, 13.5, 7.6, 1.5),
    _f("uthappam-onion", "Onion Uthappam", "tamil_nadu", "breakfast", "1 piece (140g)", 140, "piece", 235, 5.8, 39.0, 5.8, 2.4),
    _f("ragi-mudde-ball", "Ragi Ball (Ragi Kali / Mudde)", "south_indian", "meal", "1 ball (150g)", 150, "piece", 168, 3.8, 36.0, 0.7, 4.8),
    _f("kambu-koozh-cup", "Kambu Koozh (Pearl Millet Porridge)", "tamil_nadu", "beverage", "1 glass (250ml)", 250, "ml", 130, 4.2, 24.5, 1.5, 3.0),
    _f("sambar-cup", "Sambar (Toor Dal & Veg)", "tamil_nadu", "curry", "1 cup (200ml)", 200, "cup", 118, 4.8, 16.5, 3.2, 3.8),
    _f("rasam-cup", "Tomato Rasam", "tamil_nadu", "curry", "1 cup (200ml)", 200, "cup", 58, 1.4, 9.0, 1.8, 1.2),
    _f("mor-kuzhambu-cup", "Mor Kuzhambu", "tamil_nadu", "curry", "1 cup (180ml)", 180, "cup", 125, 3.6, 8.5, 8.5, 1.0),
    _f("coconut-chutney-tbsp", "Coconut Chutney", "south_indian", "curry", "2 tbsp (40g)", 40, "tbsp", 92, 1.4, 4.2, 8.0, 2.0),
    _f("tomato-chutney-tbsp", "Kara / Tomato Chutney", "tamil_nadu", "curry", "2 tbsp (40g)", 40, "tbsp", 56, 0.9, 5.8, 3.4, 1.1),
    _f("curd-rice-cup", "Curd Rice (Thayir Sadam)", "tamil_nadu", "rice", "1 cup (220g)", 220, "cup", 265, 6.8, 43.0, 6.8, 0.8),
    _f("lemon-rice-cup", "Lemon Rice (Elumichai Sadam)", "tamil_nadu", "rice", "1 cup (200g)", 200, "cup", 295, 5.0, 49.0, 8.6, 1.8),
    _f("tamarind-rice-cup", "Puliyodarai (Tamarind Rice)", "tamil_nadu", "rice", "1 cup (200g)", 200, "cup", 325, 5.2, 52.0, 10.5, 2.2),
    _f("bisi-bele-bath", "Sambar Sadam / Bisi Bele Bath", "south_indian", "rice", "1 cup (240g)", 240, "cup", 315, 8.5, 48.0, 9.5, 4.6),
    _f("parotta-1pc", "Malabar / Madurai Parotta", "tamil_nadu", "bread", "1 piece (85g)", 85, "piece", 275, 5.6, 38.0, 11.2, 1.4),
    _f("chicken-chettinad", "Chicken Chettinad", "tamil_nadu", "curry", "1 cup (180g)", 180, "cup", 295, 24.0, 8.5, 18.0, 1.8),
    _f("filter-coffee-cup", "South Indian Filter Coffee (Milk + Sugar)", "tamil_nadu", "beverage", "1 cup (150ml)", 150, "cup", 88, 2.6, 12.0, 3.2, 0.0),

    # ── Kerala Classics ──
    _f("appam-1pc", "Appam (Vellayappam)", "kerala", "breakfast", "1 piece (70g)", 70, "piece", 122, 2.1, 24.5, 1.6, 0.7),
    _f("idiappam-2pc", "Idiappam (String Hoppers)", "kerala", "breakfast", "2 pieces (110g)", 110, "serving", 178, 3.2, 38.5, 0.9, 1.4),
    _f("puttu-rice-1pc", "Rice Puttu (1 cylinder piece)", "kerala", "breakfast", "1 piece (140g)", 140, "piece", 232, 4.1, 46.0, 3.2, 2.2),
    _f("wheat-puttu-1pc", "Wheat Puttu", "kerala", "breakfast", "1 piece (140g)", 140, "piece", 224, 6.2, 42.0, 3.4, 4.8),
    _f("kadala-curry-cup", "Kerala Kadala Curry (Black Chickpea)", "kerala", "curry", "1 cup (180g)", 180, "cup", 215, 9.2, 26.0, 8.2, 6.5),
    _f("avial-cup", "Avial (Mixed Veg & Coconut)", "kerala", "curry", "1 cup (180g)", 180, "cup", 162, 3.4, 15.0, 10.2, 4.2),
    _f("kerala-fish-curry", "Kerala Fish Curry (Meen Curry)", "kerala", "curry", "1 cup (180g)", 180, "cup", 225, 22.0, 5.5, 12.5, 1.2),
    _f("egg-roast-kerala", "Kerala Egg Roast (2 eggs)", "kerala", "curry", "1 serving (170g)", 170, "serving", 268, 13.8, 10.5, 19.0, 1.8),
    _f("kerala-matta-rice", "Kerala Matta Rice (Cooked)", "kerala", "rice", "1 cup (180g)", 180, "cup", 212, 4.4, 45.0, 1.2, 2.1),

    # ── North Indian & Pan-Indian Staples ──
    _f("chapati-1pc", "Chapati / Phulka (Whole Wheat)", "north_indian", "bread", "1 piece (35g)", 35, "piece", 95, 3.1, 18.5, 0.9, 2.6),
    _f("tandoori-roti-1pc", "Tandoori Roti (Plain)", "north_indian", "bread", "1 piece (45g)", 45, "piece", 122, 3.8, 24.0, 1.1, 3.0),
    _f("aloo-paratha-1pc", "Aloo Paratha (with light oil/ghee)", "north_indian", "breakfast", "1 piece (120g)", 120, "piece", 285, 6.2, 42.0, 10.2, 4.0),
    _f("paneer-paratha-1pc", "Paneer Paratha", "north_indian", "breakfast", "1 piece (130g)", 130, "piece", 335, 11.5, 38.0, 15.0, 3.5),
    _f("poha-cup", "Kanda Poha (Flattened Rice)", "north_indian", "breakfast", "1 cup (180g)", 180, "cup", 248, 4.5, 42.0, 6.8, 2.4),
    _f("besan-chilla-1pc", "Besan Chilla (Chickpea Flour Crepe)", "north_indian", "breakfast", "1 piece (80g)", 80, "piece", 142, 6.8, 17.5, 4.8, 3.6),
    _f("moong-dal-chilla", "Moong Dal Chilla", "north_indian", "breakfast", "1 piece (85g)", 85, "piece", 136, 7.6, 17.0, 3.8, 3.2),
    _f("steamed-white-rice", "Steamed White Rice", "indian", "rice", "1 cup (160g)", 160, "cup", 208, 4.2, 45.0, 0.4, 0.6, is_estimated=False),
    _f("steamed-brown-rice", "Steamed Brown Rice", "indian", "rice", "1 cup (160g)", 160, "cup", 195, 4.5, 41.0, 1.5, 2.9, is_estimated=False),
    _f("dal-tadka-cup", "Dal Tadka (Yellow Lentils)", "north_indian", "curry", "1 cup (200g)", 200, "cup", 215, 9.8, 26.5, 7.6, 5.2),
    _f("dal-makhani-cup", "Dal Makhani", "north_indian", "curry", "1 cup (200g)", 200, "cup", 315, 10.5, 28.0, 17.5, 5.5),
    _f("rajma-masala-cup", "Rajma Masala (Kidney Beans)", "north_indian", "curry", "1 cup (200g)", 200, "cup", 235, 10.4, 31.0, 7.2, 7.8),
    _f("chana-masala-cup", "Chana Masala (Chickpeas)", "north_indian", "curry", "1 cup (200g)", 200, "cup", 248, 10.0, 34.0, 7.8, 7.4),
    _f("palak-paneer-cup", "Palak Paneer", "north_indian", "curry", "1 cup (200g)", 200, "cup", 285, 13.5, 10.0, 21.5, 3.6),
    _f("paneer-bhurji-cup", "Paneer Bhurji", "north_indian", "protein", "1 cup (150g)", 150, "cup", 320, 18.0, 7.5, 24.0, 1.4),
    _f("paneer-butter-masala", "Paneer Butter Masala", "north_indian", "curry", "1 cup (200g)", 200, "cup", 385, 13.0, 15.5, 30.0, 2.0),
    _f("chicken-curry-cup", "Home-Style Chicken Curry", "indian", "curry", "1 cup (200g)", 200, "cup", 275, 24.5, 8.0, 16.0, 1.5),
    _f("tandoori-chicken-1pc", "Tandoori Chicken (Leg/Breast)", "north_indian", "protein", "1 piece (150g)", 150, "piece", 245, 31.0, 3.5, 11.5, 0.5),
    _f("chicken-biryani-plate", "Chicken Biryani", "indian", "rice", "1 plate (320g)", 320, "serving", 510, 26.0, 58.0, 19.0, 2.5),
    _f("veg-pulao-cup", "Vegetable Pulao", "indian", "rice", "1 cup (200g)", 200, "cup", 265, 5.2, 44.0, 7.5, 2.8),
    _f("moong-dal-khichdi", "Moong Dal Khichdi", "indian", "meal", "1 cup (220g)", 220, "cup", 238, 8.6, 39.0, 5.2, 3.8),
    _f("sprouts-salad-cup", "Moong Sprouts Salad", "indian", "snack", "1 cup (120g)", 120, "cup", 118, 8.4, 18.5, 1.1, 4.8),
    _f("curd-yogurt-cup", "Plain Curd / Dahi (Homemade)", "indian", "protein", "1 cup (150g)", 150, "cup", 98, 5.2, 6.8, 5.4, 0.0),
    _f("buttermilk-glass", "Buttermilk (Chaas / Neer Mor)", "indian", "beverage", "1 glass (250ml)", 250, "ml", 48, 2.4, 4.5, 2.1, 0.0),
    _f("masala-chai-cup", "Masala Chai (Milk + 1 tsp Sugar)", "indian", "beverage", "1 cup (150ml)", 150, "cup", 82, 2.4, 11.5, 2.8, 0.0),

    # ── High-Protein & Whole Foods (India + International) ──
    _f("boiled-egg-1pc", "Boiled Egg (Whole)", "international", "protein", "1 large egg (50g)", 50, "piece", 78, 6.3, 0.6, 5.3, 0.0, "USDA Estimate", False),
    _f("egg-white-1pc", "Egg White (Boiled)", "international", "protein", "1 egg white (33g)", 33, "piece", 17, 3.6, 0.2, 0.1, 0.0, "USDA Estimate", False),
    _f("egg-omelette-2", "2-Egg Vegetable Omelette", "international", "breakfast", "2 eggs (130g)", 130, "serving", 215, 13.5, 3.5, 16.5, 0.8),
    _f("chicken-breast-100g", "Grilled Chicken Breast", "international", "protein", "100g cooked", 100, "grams", 165, 31.0, 0.0, 3.6, 0.0, "USDA Estimate", False),
    _f("fish-rohu-100g", "Rohu / Fresh Fish (Pan-seared)", "indian", "protein", "100g cooked", 100, "grams", 142, 21.0, 0.0, 6.2, 0.0),
    _f("salmon-100g", "Grilled Salmon", "international", "protein", "100g cooked", 100, "grams", 206, 22.0, 0.0, 12.4, 0.0, "USDA Estimate", False),
    _f("paneer-raw-100g", "Fresh Paneer (Cottage Cheese)", "indian", "protein", "100g", 100, "grams", 265, 18.3, 3.4, 20.8, 0.0, is_estimated=False),
    _f("tofu-100g", "Firm Tofu", "international", "protein", "100g", 100, "grams", 144, 15.8, 2.8, 8.7, 1.9, "USDA Estimate", False),
    _f("soya-chunks-50g", "Soya Chunks (Dry weight 50g, boiled)", "indian", "protein", "50g dry (~150g cooked)", 50, "grams", 172, 26.0, 16.5, 0.3, 6.5, is_estimated=False),
    _f("whey-protein-scoop", "Whey Protein Isolate/Concentrate", "international", "protein", "1 scoop (32g)", 32, "serving", 122, 24.0, 3.0, 1.5, 0.5, "Label Average", True),
    _f("greek-yogurt-150g", "Plain Greek Yogurt / Hung Curd", "international", "protein", "150g", 150, "grams", 110, 15.0, 5.5, 3.0, 0.0, "USDA Estimate", False),
    _f("milk-toned-250ml", "Toned Milk (250ml)", "indian", "beverage", "1 glass (250ml)", 250, "ml", 148, 7.8, 12.0, 7.5, 0.0, is_estimated=False),
    _f("milk-skim-250ml", "Skim / Double Toned Milk (250ml)", "indian", "beverage", "1 glass (250ml)", 250, "ml", 105, 8.2, 12.2, 2.2, 0.0, is_estimated=False),
    _f("rolled-oats-50g", "Rolled Oats (Dry 50g)", "international", "breakfast", "50g dry (~1/2 cup)", 50, "grams", 190, 6.6, 33.5, 3.4, 5.0, "USDA Estimate", False),
    _f("peanut-butter-1tbsp", "Natural Peanut Butter", "international", "snack", "1 tbsp (16g)", 16, "tbsp", 94, 4.0, 3.2, 8.0, 1.0, "USDA Estimate", False),
    _f("almonds-10pc", "Almonds (Raw)", "international", "snack", "10 almonds (12g)", 12, "piece", 70, 2.5, 2.6, 6.0, 1.5, "USDA Estimate", False),
    _f("whole-wheat-bread-2", "Whole Wheat Bread", "international", "bread", "2 slices (60g)", 60, "serving", 148, 6.0, 27.0, 2.0, 3.6, "USDA Estimate", False),

    # ── Fruits & Vegetables ──
    _f("banana-1pc", "Banana (Medium / Robusta)", "indian", "fruit", "1 medium (118g)", 118, "piece", 105, 1.3, 27.0, 0.4, 3.1, "USDA Estimate", False),
    _f("yelakki-banana-1pc", "Small Banana (Yelakki / Poovan)", "tamil_nadu", "fruit", "1 small (65g)", 65, "piece", 62, 0.8, 15.5, 0.2, 1.8),
    _f("apple-1pc", "Apple (Medium)", "international", "fruit", "1 medium (182g)", 182, "piece", 95, 0.5, 25.0, 0.3, 4.4, "USDA Estimate", False),
    _f("guava-1pc", "Guava (Koyya)", "indian", "fruit", "1 medium (100g)", 100, "piece", 68, 2.5, 14.3, 1.0, 5.4, is_estimated=False),
    _f("papaya-cup", "Papaya Cubes", "indian", "fruit", "1 cup (145g)", 145, "cup", 62, 0.7, 15.7, 0.4, 2.5, "USDA Estimate", False),
    _f("watermelon-cup", "Watermelon Cubes", "indian", "fruit", "1 cup (152g)", 152, "cup", 46, 0.9, 11.5, 0.2, 0.6, "USDA Estimate", False),
    _f("pomegranate-cup", "Pomegranate Arils", "indian", "fruit", "1/2 cup (87g)", 87, "cup", 72, 1.5, 16.3, 1.0, 3.5, "USDA Estimate", False),
    _f("mango-cup", "Mango Cubes (Alphonso / Banganapalli)", "indian", "fruit", "1 cup (165g)", 165, "cup", 99, 1.4, 24.7, 0.6, 2.6, "USDA Estimate", False),
    _f("steamed-veg-cup", "Steamed Mixed Vegetables", "international", "vegetable", "1 cup (150g)", 150, "cup", 72, 3.2, 14.0, 0.5, 4.5, "USDA Estimate", False),
    _f("poriyal-beans-cup", "Beans / Cabbage Poriyal", "tamil_nadu", "vegetable", "1 cup (130g)", 130, "cup", 112, 3.0, 11.0, 6.2, 4.2),
    _f("cucumber-salad-cup", "Cucumber Tomato Salad", "indian", "vegetable", "1 cup (150g)", 150, "cup", 28, 1.1, 6.0, 0.2, 1.6),
    _f("sweet-potato-150g", "Boiled Sweet Potato", "indian", "vegetable", "1 medium (150g)", 150, "grams", 135, 2.4, 31.0, 0.2, 4.5, is_estimated=False),
]


# Second wave: regional Indian, street food, sweets and international dishes.
from app.core.food_seed_more import more_foods  # noqa: E402

CURATED_FOODS += more_foods(_f)

# Third wave: single pieces ("1 idiyappam", "1 gulab jamun").
from app.core.food_seed_singles import single_foods  # noqa: E402

CURATED_FOODS += single_foods(_f)

# Words people type that differ from the catalog name ("pongal" finds "Ven Pongal" already; these
# cover spellings and local names). Searched together with the name.
SEARCH_ALIASES: dict[str, str] = {
    "pongal": "ven pongal sakkarai pongal",
    "kozhukattai": "modak",
    "thayir": "curd",
    "mor": "buttermilk",
    "chaas": "buttermilk",
    "sadam": "rice",
    "saadam": "rice",
    "chapathi": "chapati",
    "roti": "chapati",
    "paratha": "parotta paratha",
    "porotta": "parotta",
    "biriyani": "biryani",
    "briyani": "biryani",
    "omlet": "omelette",
    "omelet": "omelette",
    "egg": "egg",
    "kozhi": "chicken",
    "koli": "chicken",
    "meen": "fish",
    "eral": "prawn",
    "keerai": "spinach keerai",
    "kurma": "kurma korma",
    "korma": "kurma",
    "vadai": "vada",
    "vadey": "vada",
    "uttapam": "uthappam",
    "uthapam": "uthappam",
    "dosai": "dosa",
    "idly": "idli",
    "sambhar": "sambar",
    "rasam": "rasam",
    "kanji": "porridge koozh",
    "coffee": "coffee",
    "tea": "chai tea",
    "chai": "chai tea",
    "noodles": "noodles",
    "maggi": "noodles",
}

def seed_food_catalog(db: Session) -> int:
    """Idempotently inserts curated foods that don't already exist by slug."""
    existing_slugs = {
        row[0]
        for row in db.query(PersonalFoodItem.slug)
        .filter(PersonalFoodItem.user_id.is_(None), PersonalFoodItem.slug.isnot(None))
        .all()
    }
    added = 0
    for item in CURATED_FOODS:
        if item["slug"] in existing_slugs:
            continue
        db.add(PersonalFoodItem(user_id=None, **item))
        added += 1
    if added:
        db.commit()
    return added
