/**
 * Where REPSI's installable apps live. The GitHub release workflow (.github/workflows/release.yml)
 * publishes fixed file names, so `latest/download/<name>` always points at the newest release.
 */
export const GITHUB_REPO_URL = "https://github.com/repsi-technologies/repsi-core";
export const GITHUB_RELEASES_URL = `${GITHUB_REPO_URL}/releases`;
export const GITHUB_LATEST_RELEASE_URL = `${GITHUB_RELEASES_URL}/latest`;

const latestAsset = (name: string) => `${GITHUB_LATEST_RELEASE_URL}/download/${name}`;

export const DOWNLOADS = {
  androidApk: latestAsset("Repsi-android.apk"),
  windowsSetup: latestAsset("Repsi-windows-setup.exe"),
  windowsMsi: latestAsset("Repsi-windows.msi"),
  macDmg: latestAsset("Repsi-macos.dmg"),
  linuxAppImage: latestAsset("Repsi-linux.AppImage"),
  linuxDeb: latestAsset("Repsi-linux.deb"),
} as const;

/** The installable web app (Flutter PWA) for iPhone and iPad: Safari → Share → Add to Home Screen. */
export const PWA_URL = "https://app.repsi.app";
