"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "1.1.1",
    "notes": [
        "Report an AI answer that is wrong, unsafe or offensive, right under the answer",
        "Your report goes to the Repsi team, never to your gym",
        "Your activities are private to you, so the choice of who sees them is gone",
        "The privacy policy explains more clearly how your data is used",
        "Meal plans from the AI Coach show their real numbers and can be saved",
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
