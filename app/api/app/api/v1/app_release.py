"""Latest app release, so installed apps can offer an update and show what's new. Public."""
from fastapi import APIRouter

router = APIRouter(prefix="/app", tags=["App release"])

_DOWNLOAD = "https://github.com/repsi-technologies/repsi-core/releases/latest/download"

# Bump on every release (the Flutter app compares its own APP_VERSION with this).
LATEST = {
    "version": "0.2.5",
    "notes": [
        "Gym setup verifies your mobile on WhatsApp (and your email) before the gym is created: no unverified numbers",
        "Add all your membership plans, how many trainers you need and the features you want while setting up",
        "Add UPI ID, UPI number, payment QR and bank details during setup so members can pay from day one",
        "Web: no more blank lists after sign-in, and the sign-in page goes straight to login with the right colours",
        "Super admin: the global members list loads again",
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
