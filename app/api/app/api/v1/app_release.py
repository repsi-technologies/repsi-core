"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.3.2",
    "notes": [
        "Sign in with Google, a code to your mobile number, or your mobile number and password, all on the first screen",
        "On Android, updates now come from Google Play",
        "Add a member or trainer with just a name and mobile number: they sign in with that number, no password to share. If they already use REPSI, enter their REPSI ID",
        "Privacy policy and Delete account are now in Settings for everyone",
        "Today's check-ins, busiest time and visit streaks now follow your gym's own clock, so early morning visits count on the right day",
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
