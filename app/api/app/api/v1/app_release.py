"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
# Only together with the vX.Y.Z tag: the download links must already offer this version.
LATEST = {
    "version": "1.3.1",
    "notes": [
        "Share or save a picture of any walk, workout or day of steps, not only runs",
        "Tap a past activity in Progress to open it",
        "The shop shows every product, with its picture in the browser too",
        "Gyms: switching staff or trainers back on now works, within your plan's limits",
        "The password box can always be edited, also after you show the password and go back to your email",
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
