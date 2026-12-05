"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.1",
    "notes": [
        "Workouts show In progress and Completed instead of Start once you've trained",
        "AI workout plans now match your days and focus (e.g. 4 full-body days)",
        "Daily, weekly, monthly and yearly workout analytics",
        "Trainers can ask to join a gym with its code; owners can add a trainer by REPSI ID",
        "Fixes: goal editing, CRM stage names, gym name on switch screen, dark-mode text, water edit on Nutrition",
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
