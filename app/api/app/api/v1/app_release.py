"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.3.1",
    "notes": [
        "Sign in with Google first, then your mobile number, then email and password. A new mobile sign-up needs only your name",
        "Add a member or trainer with just a name and mobile number: they sign in with that number, no password to share. If they already use REPSI, enter their REPSI ID",
        "Privacy policy and Delete account are now in Settings for everyone",
        "Today's check-ins, busiest time and visit streaks now follow your gym's own clock, so early morning visits count on the right day",
        "Fixes: the renewals list opens when a member has no email, and shows each member once",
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
