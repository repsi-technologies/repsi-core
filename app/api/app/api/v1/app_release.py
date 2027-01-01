"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
# Only together with the vX.Y.Z tag: the download links must already offer this version.
LATEST = {
    "version": "1.3.0",
    "notes": [
        "Start workout now starts one, at the gym or at home, with five workouts that need no equipment",
        "Choose how far you want to run, the kind of run and your shoes, and see your numbers full screen",
        "Save a picture of your run to your phone, or share it straight after you finish",
        "A simpler food page: tap any food to change the amount, and recent foods ask how much first",
        "Plainer words on every member screen",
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
