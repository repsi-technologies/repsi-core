"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "1.0.0",
    "notes": [
        "A new look on every screen, in light and dark, with photos and calmer colours",
        "Personal trainers can use Repsi without a gym: clients, workout and diet plans, a calendar, video calls, payments and reminders",
        "Running, walking, steps, food and progress are clearer and easier to use",
        "Gym owners can use a coupon code when they pay for Repsi",
        "Anyone can open a gym's public page again without signing in",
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
