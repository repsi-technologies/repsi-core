"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.8",
    "notes": [
        "Sections can carry their own monthly fee, set during gym setup or from settings, and approving a member uses it automatically",
        "Fee reminders, the dues list and the member export can be narrowed to one section",
        "Payment screenshots are read for the UTR and amount, and the gym is warned when they do not match the dues",
        "Members can download a receipt for every paid fee",
        "Fixes: the sign-in code boxes work with screen readers, and the control center opens from the app already signed in",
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
