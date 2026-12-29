"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "1.1.3",
    "notes": [
        "The Growth plan now covers any number of members, with 10 trainers and 10 staff per branch",
        "Growth and Pro include free setup: we set up your account and bring in your member list",
        "On my.repsi.app, billing opens in its own tab, so your place in Repsi stays open",
        "On my.repsi.app, a business without an active plan can choose one from its home screen",
        "If a payment page can't open, Repsi says so clearly and nothing is charged",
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
