"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.4",
    "notes": [
        "Approve join requests with a plan, joining date, next due date, dues, trainer and category in one step",
        "The sidebar stays on every page on tablets and computers, with a button to hide it to icons",
        "College gyms: hostellers with no fee, roll numbers, duplicate UTR check, bulk approvals, vacation freeze",
        "WhatsApp reminder the day before fees are due, plus reminders on the due date and when overdue",
        "Super admin: gyms and users open the full control center (lifetime free, approvals, audit)",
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
