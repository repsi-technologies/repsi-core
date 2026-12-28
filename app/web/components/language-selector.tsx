"use client";

import React, { useState } from "react";
import { Globe, Check } from "lucide-react";
import { useTranslation } from "@/lib/i18n";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Button } from "@/components/ui/button";

interface LanguageSelectorProps {
  className?: string;
  variant?: "ghost" | "outline" | "default";
  showLabel?: boolean;
  /** On a black bar: white text, dark button. */
  onDark?: boolean;
}

export function LanguageSelector({
  className = "",
  variant = "ghost",
  showLabel = true,
  onDark = false,
}: LanguageSelectorProps) {
  const { language, setLanguage, languages, currentLanguageMeta, t } = useTranslation();
  const [open, setOpen] = useState(false);

  return (
    <DropdownMenu open={open} onOpenChange={setOpen}>
      <DropdownMenuTrigger asChild>
        <Button
          variant={variant}
          size="sm"
          className={`h-8 px-2.5 gap-1.5 text-xs font-semibold rounded-lg border transition-colors ${onDark ? "border-[#4A4A4A] bg-transparent text-white hover:bg-[#262626] hover:text-white" : "border-[var(--border)] bg-[var(--surface)] hover:bg-[var(--surface-hover)] text-[var(--text)]"} ${className}`}
          title={t("lang.title")}
          aria-label={t("lang.title")}
        >
          <span className={`flex items-center justify-center w-4 h-4 rounded text-xs font-bold ${onDark ? "bg-white/20 text-white" : "bg-[var(--primary)]/20 text-[var(--primary-dark)]"}`}>
            {currentLanguageMeta.badge}
          </span>
          <Globe className={`h-3.5 w-3.5 ${onDark ? "text-[#C4C4C4]" : "text-[var(--text-muted)]"}`} />
          {showLabel && <span className="hidden sm:inline" lang={currentLanguageMeta.code}>{currentLanguageMeta.nativeName}</span>}
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent
        align="end"
        className="w-48 p-1.5 rounded-xl border border-[var(--border)] bg-[var(--surface)] shadow-xl z-50 animate-in fade-in-50 zoom-in-95"
      >
        <div className="px-2 py-1.5 text-xs font-bold text-[var(--text-muted)] border-b border-[var(--border)] mb-1">
          {t("lang.title")}
        </div>
        {languages.map((lang) => {
          const isSelected = lang.code === language;
          return (
            <DropdownMenuItem
              key={lang.code}
              onClick={() => {
                setLanguage(lang.code);
                setOpen(false);
              }}
              className={`flex items-center justify-between px-2.5 py-2 text-xs rounded-lg cursor-pointer transition-colors ${
                isSelected
                  ? "bg-[var(--primary)]/10 text-[var(--primary-dark)] font-bold"
                  : "text-[var(--text)] hover:bg-[var(--surface-hover)]"
              }`}
            >
              <div className="flex items-center gap-2">
                <span className="flex items-center justify-center w-5 h-5 rounded bg-[var(--surface-hover)] text-xs font-bold text-[var(--text)]">
                  {lang.badge}
                </span>
                <div className="flex flex-col">
                  <span className="font-medium" lang={lang.code}>{lang.nativeName}</span>
                  <span className="text-xs text-[var(--text-muted)] font-normal">
                    {lang.label}
                    {lang.status === "beta" && <span className="ms-1 rounded px-1 bg-[var(--surface-hover)]">{t("lang.beta")}</span>}
                  </span>
                </div>
              </div>
              {isSelected && <Check className="h-4 w-4 text-[var(--primary-dark)]" />}
            </DropdownMenuItem>
          );
        })}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
