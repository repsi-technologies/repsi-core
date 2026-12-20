"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.5.0",
    "notes": [
        "Screens you have already opened come back at once, without a loading screen",
        "The menu on a computer is grouped: Members, Money, Training, Grow, Team and Gym",
        "Sign-in is simpler: Google, Mobile OTP or Email / password, with a side for gym owners and a side for personal use",
        "Dashboards have photos and friendlier empty screens",
        "Form messages now sit under the box they belong to",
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
