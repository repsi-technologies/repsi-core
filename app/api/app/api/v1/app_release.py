"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.0",
    "notes": [
        "GPS that keeps tracking: auto-reconnects and switches to raw satellite GPS when the signal drops",
        "Plan your week: pick muscles per day (e.g. Monday chest + biceps), add, remove and reorder exercises",
        "Edit water: remove a wrong glass, add any amount, change your daily goal",
        "AI coach with simple choices instead of chat, plus clearer free credits",
        "Owner tools in the app: trainers, classes, receipts, offers, reports, CRM, broadcasts, website, settings",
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
