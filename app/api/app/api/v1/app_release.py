"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "1.1.0",
    "notes": [
        "A new look in flame orange and black, in light and dark, fitted to every screen size",
        "The home screen shows who is in now, what you collected, who still owes and whose plan is ending",
        "Front desk staff have their own home, with members, check-ins and their shift",
        "Each business sees its own currency",
        "Clearer words for gyms, fitness studios and every fitness business, in four languages",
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
