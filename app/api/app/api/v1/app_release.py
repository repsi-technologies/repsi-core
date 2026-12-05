"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.2",
    "notes": [
        "Your REP ID: gyms invite you as a member or trainer, you accept in the app",
        "Separate gym and trainer codes; owners no longer create accounts for people",
        "In-app notifications now show in personal mode, plus an email verification prompt",
        "Shop: search, Amazon and Nutrabay products, more categories",
        "Fixes: stuck activity uploads, nutrition future dates, settings links, compact AI allowance",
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
