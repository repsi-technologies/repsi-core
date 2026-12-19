"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.3.0",
    "notes": [
        "Member photos on lists, profiles and attendance, with a clear Paid, Due or Expired label on each person",
        "Check in at the entrance by typing a mobile number on a tablet: open Check-in Tablets to set one up",
        "Gym events, today's birthdays, and member counts by group and by plan",
        "A new black and white look with bigger headlines, larger photos and a redrawn app icon",
        "Fixes: payments recorded at the desk now clear what a member owes, adding a member keeps their name, and reports and step counts are right just after midnight",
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
