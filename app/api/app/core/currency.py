"""The currency a new business starts with, from its country. The owner can change it in Settings."""
EURO = {"AT", "BE", "CY", "DE", "EE", "ES", "FI", "FR", "GR", "HR", "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PT", "SI", "SK"}
BY_COUNTRY = {"IN": "INR", "GB": "GBP", "AE": "AED", "SG": "SGD", "AU": "AUD"}


def currency_for_country(code: str | None) -> str:
    code = (code or "IN").strip().upper()
    return BY_COUNTRY.get(code) or ("EUR" if code in EURO else "USD")
