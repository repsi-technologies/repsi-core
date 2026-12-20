/** The REPSI app (Flutter). Signing in and everything a gym, trainer, member or personal user does lives there. */
export const APP_URL = process.env.NEXT_PUBLIC_REPSI_APP_URL || "https://my.repsi.app";

export const appLink = (path: string) => new URL(path, APP_URL).toString();
