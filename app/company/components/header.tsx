"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { NAV } from "@/lib/site";
import mark from "@/app/icon.png";

export function Header() {
  const path = usePathname();
  return (
    <header className="wrap header">
      <Link href="/" className="brand">
        <Image src={mark} alt="" width={36} height={36} priority />
        <span>Repsi Technologies</span>
      </Link>
      <nav aria-label="Main">
        {NAV.map((n) => (
          <Link key={n.href} href={n.href} aria-current={path === n.href ? "page" : undefined}>
            {n.label}
          </Link>
        ))}
      </nav>
    </header>
  );
}
