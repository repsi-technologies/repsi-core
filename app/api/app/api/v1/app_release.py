"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
# Only together with the vX.Y.Z tag: the download links must already offer this version.
LATEST = {
    "version": "1.2.0",
    "notes": [
        "Six-pack goal: a weekly run and lifting plan, weight and waist, and private progress photos",
        "Runs show every km, your fastest and slowest, and how you did last time on the same route",
        "Share a run to Instagram as a see-through sticker, a pace card or a route card",
        "Food has real photos and easy portions, plus barcode scan and quick calories",
        "Bring your history from Strava and MyFitnessPal, and add watch workouts by themselves",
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
