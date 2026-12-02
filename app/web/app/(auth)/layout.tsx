// Auth layout — centered, clean, no sidebar
// Shared by login, signup, forgot-password, etc.

import Link from "next/link";
import Image from "next/image";
import { GoogleAuthProvider } from "@/components/providers/google-auth-provider";
import { ThemeToggle } from "@/components/ui/theme-toggle";

export default function AuthLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] flex flex-col justify-between selection:bg-[var(--primary)]/20 selection:text-[var(--primary-dark)]">
      {/* Quiet header: logo home and the theme toggle. The browser's own back button covers navigation. */}
      <header className="px-4 py-4 sm:px-8 sm:py-6 flex items-center justify-between shrink-0">
        <Link href="/" className="inline-block transition-opacity hover:opacity-80">
          <Image
            src="/logos/logo-dark.png"
            alt="REPSI"
            width={120}
            height={40}
            className="h-6 sm:h-7 w-auto object-contain dark:invert"
            priority
          />
        </Link>
        <ThemeToggle />
      </header>

      {/* Center - Uses my-auto so it stays centered when there is space, but never clips at the top when vertical space is constrained */}
      <main className="flex-1 flex flex-col items-center px-4 py-4 sm:py-6">
        <div className="w-full flex flex-col items-center my-auto">
          <GoogleAuthProvider>{children}</GoogleAuthProvider>
        </div>
      </main>

      {/* Footer - Tiny at bottom */}
      <footer className="py-6 text-center text-xs text-[#8A9690] shrink-0">
        <p>
          © {new Date().getFullYear()} REPSI Technologies ·{" "}
          <Link href="/privacy" className="hover:text-[var(--text)] transition-colors">
            Privacy
          </Link>{" "}
          ·{" "}
          <Link href="/terms" className="hover:text-[var(--text)] transition-colors">
            Terms
          </Link>
        </p>
      </footer>
    </div>
  );
}
