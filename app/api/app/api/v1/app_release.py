"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.7",
    "notes": [
        "One app for everyone: your personal home and tabs stay the same, and joining a gym adds its pass, fees, trainer and plan to it",
        "Gym setup asks for your member sections and lets you invite trainers by REP ID; add a section right from the approval screen",
        "Owners see fees owed on the dashboard, can send themselves a test reminder, and learn why a member was not reached",
        "Android: a home screen widget with today's steps, streak and water, and alerts in the notification shade",
        "Fixes: the goal question is asked once per account, and the sidebar highlights the page you are on",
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
