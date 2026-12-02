"use client";

import { GoogleOAuthProvider } from "@react-oauth/google";

/**
 * Loads Google's sign-in script only where a Google button is shown (sign-in pages and account
 * settings), instead of on every page from the root layout.
 */
export function GoogleAuthProvider({ children }: { children: React.ReactNode }) {
  return (
    <GoogleOAuthProvider clientId={process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID || "placeholder"}>
      {children}
    </GoogleOAuthProvider>
  );
}
