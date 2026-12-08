"""
A picture for every dish: an emoji chosen from the dish name, falling back to its category.

Apps draw it on a tinted tile next to the dish. Keywords are checked in order, so the more
specific ones ("biryani", "dosa") come before the generic ones ("rice", "chicken").
"""
import re

_KEYWORDS: list[tuple[tuple[str, ...], str]] = [
    (("biryani", "pulao", "fried rice", "khichdi", "pongal", "bisi bele", "bisibele"), "🍛"),
    (("idli", "idly", "idiyappam", "appam", "puttu", "kozhukattai", "modak", "dhokla"), "🍚"),
    (("dosa", "uthappam", "pesarattu", "adai", "chilla", "pancake"), "🥞"),
    (("vada", "vadai", "bonda", "bajji", "pakora", "samosa", "kachori", "pazham pori", "falafel"), "🧆"),
    (("parotta", "paratha", "chapati", "phulka", "roti", "naan", "puri", "poori", "bhatura", "thepla", "kulcha"), "🫓"),
    (("momo", "dumpling"), "🥟"),
    (("sushi",), "🍣"),
    (("noodle", "ramen", "pad thai", "hakka"), "🍜"),
    (("pasta", "spaghetti"), "🍝"),
    (("pizza",), "🍕"),
    (("burger",), "🍔"),
    (("fries",), "🍟"),
    (("sandwich", "toast", "bread", "pav"), "🍞"),
    (("shawarma", "wrap", "roll", "burrito"), "🌯"),
    (("taco",), "🌮"),
    (("salad", "sprouts"), "🥗"),
    (("egg", "omelette", "omelet"), "🥚"),
    (("chicken", "kozhi"), "🍗"),
    (("mutton", "beef", "lamb", "keema"), "🍖"),
    (("prawn", "shrimp", "eral"), "🍤"),
    (("fish", "meen", "salmon", "rohu", "macher"), "🐟"),
    (("paneer", "cheese", "tofu"), "🧀"),
    (("sambar", "rasam", "dal", "kuzhambu", "kootu", "curry", "kurma", "korma", "masala", "stew", "saaru", "kadhi", "rajma", "chana", "chole"), "🍲"),
    (("chutney", "podi", "pickle", "raita", "hummus"), "🥣"),
    (("payasam", "kheer"), "🍮"),
    (("gulab", "rasgulla", "jalebi", "ladoo", "laddu", "mysore pak", "katli", "halwa", "kesari", "sweet"), "🍬"),
    (("ice cream",), "🍨"),
    (("cake",), "🍰"),
    (("cookie", "biscuit"), "🍪"),
    (("chocolate",), "🍫"),
    (("coffee",), "☕"),
    (("tea", "chai"), "🍵"),
    (("milk", "lassi", "buttermilk", "chaas", "curd", "yogurt", "dahi", "whey", "shake", "smoothie"), "🥛"),
    (("coconut water", "tender coconut"), "🥥"),
    (("juice", "nimbu", "jigarthanda", "sugarcane"), "🧃"),
    (("beer",), "🍺"),
    (("cola", "soda"), "🥤"),
    (("banana", "pazham"), "🍌"),
    (("apple",), "🍎"),
    (("mango",), "🥭"),
    (("watermelon",), "🍉"),
    (("grape",), "🍇"),
    (("pineapple",), "🍍"),
    (("orange",), "🍊"),
    (("kiwi",), "🥝"),
    (("pear", "guava", "chikoo", "sapota"), "🍐"),
    (("papaya", "jackfruit", "pomegranate"), "🍈"),
    (("date",), "🌴"),
    (("almond", "cashew", "peanut", "nut"), "🥜"),
    (("oats", "muesli", "cornflakes", "porridge", "koozh", "kanji"), "🥣"),
    (("corn",), "🌽"),
    (("potato", "sweet potato"), "🥔"),
    (("spinach", "keerai", "palak", "poriyal", "thoran", "avial", "veg", "vegetable", "vegetables", "sabzi", "bhindi", "gobi", "baingan", "cucumber"), "🥦"),
    (("rice", "sadam", "meals", "sadya", "mudde"), "🍚"),
    (("butter", "ghee", "oil"), "🧈"),
    (("honey", "jaggery", "sugar"), "🍯"),
    (("murukku", "papad", "mixture", "chips"), "🥨"),
]

_CATEGORY: dict[str, str] = {
    "breakfast": "🍳",
    "meal": "🍱",
    "curry": "🍲",
    "bread": "🫓",
    "rice": "🍚",
    "protein": "🍗",
    "fruit": "🍎",
    "vegetable": "🥦",
    "snack": "🥨",
    "sweet": "🍬",
    "beverage": "🥤",
}


# Whole words only (plural allowed), so "tea" doesn't match "steamed" or "pear" match "pearl".
_PATTERNS = [
    (re.compile(r"\b(?:" + "|".join(re.escape(w) for w in words) + r")(?:s|es)?\b"), emoji)
    for words, emoji in _KEYWORDS
]


def food_emoji(name: str | None, category: str | None = None) -> str:
    """An emoji for a dish name, e.g. 'Masala Dosa' -> 🥞, unknown dishes -> category or 🍽️."""
    n = (name or "").lower()
    for pattern, emoji in _PATTERNS:
        if pattern.search(n):
            return emoji
    return _CATEGORY.get((category or "").lower(), "🍽️")
