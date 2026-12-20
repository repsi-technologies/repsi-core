"use client";

import { ThemeProvider as NextThemesProvider } from "next-themes";
import { usePathname } from "next/navigation";
import { type ComponentProps } from "react";

import { isLightOnlyPath } from "@/lib/marketing-routes";

/** The saved theme applies to the app. The public site is always light; the saved choice is left alone. */
export function ThemeProvider({ children, ...props }: ComponentProps<typeof NextThemesProvider>) {
  const pathname = usePathname();
  return (
    <NextThemesProvider {...props} forcedTheme={pathname && isLightOnlyPath(pathname) ? "light" : undefined}>
      {children}
    </NextThemesProvider>
  );
}
