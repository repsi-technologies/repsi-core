"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "1.1.2",
    "notes": [
        "Repsi asks for your birth month and year once, before you first use AI",
        "Only the month and year are saved, and they are never sent to an AI company",
        "Without AI you still get Repsi's own workout, meal and coach suggestions",
        "Picked the wrong month or year? Write to contact@repsi.app and we will reset it",
        "The privacy policy explains who AI is for and what is sent",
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
