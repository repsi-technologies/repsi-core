"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.9",
    "notes": [
        "Nutrition: scan your plate with the back or front camera, or upload a food photo, then check and swap each dish before adding it",
        "Every dish has a picture, and you can add a photo to your own foods and recipes",
        "Log single pieces: one idli, one idiyappam, one gulab jamun, one momo and more",
        "A Search tab for food, with categories and a high-protein filter",
        "Meals & Recipes: save meals, home recipes split into servings, and whole-day plans, and log any of them in one tap",
        "BMI speedometer in the calculator, an animated calorie ring, and tips when protein is low or you go over",
        "Your walks and calories burned now show on the Nutrition tab",
    ],
    "downloads": {
        "android": f"{_DOWNLOAD}/Repsi-android.apk",
        "windows": f"{_DOWNLOAD}/Repsi-windows-setup.exe",
        "linux": f"{_DOWNLOAD}/Repsi-linux.AppImage",
        "web": "https://my.repsi.app",
    },
}


@router.get("/latest")
def latest_release() -> dict:
    return LATEST
