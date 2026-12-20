"""
Write the Basic plan and its extras (app/core/saas_catalog.py) to the website's price list.

    python -m scripts.export_flex_catalog

The public pricing page is static, so it reads this file instead of calling the API. A test fails when
the two differ. Touches no database.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.core.saas_catalog import flex_catalog  # noqa: E402

TARGET = Path(__file__).resolve().parents[2] / "web" / "lib" / "flex-catalog.json"

if __name__ == "__main__":
    TARGET.write_text(json.dumps(flex_catalog(), indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"Wrote {TARGET}")
