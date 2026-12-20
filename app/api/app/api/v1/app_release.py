"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.4.0",
    "notes": [
        "Everything REPSI does is now in this one app: the old dashboard on repsi.app is gone, and its links open here",
        "Members can book classes, join the waiting list and read documents their gym shares",
        "Owners: renewals due with WhatsApp reminders, check-in rules, staff roles, machines, importing members from a file, and approving several payments at once",
        "Trainers: client notes, planned sessions, programs and diet plans",
        "Workout programs can be built in the app, and leads from Instagram ads can be added to your CRM from a file",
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
