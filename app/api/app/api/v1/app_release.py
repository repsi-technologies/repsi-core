"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.6",
    "notes": [
        "Member sections: group members your way (day scholars by age, hostellers, batches) and filter by them",
        "Members see the fee they owe and send the payment screenshot; a rejected proof says why and can be sent again",
        "Turn WhatsApp fee reminders on or off from the payments page",
        "Super admin control center opens again from the app, with its own sign-in when needed",
        "Fixes: refreshing a page keeps you on it, dialog titles show in dark mode, notifications open the right screen",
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
