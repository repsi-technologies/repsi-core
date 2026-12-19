"use client";

import { useCallback, useEffect, useState } from "react";
import { ExternalLink, RefreshCw, ShoppingBag, Ticket } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { shopApi, type SponsoredOffer } from "@/lib/personal-api";
import { cn } from "@/lib/utils";

const CATEGORIES = [
  { key: "", label: "All" },
  { key: "supplements", label: "Supplements" },
  { key: "nutrition", label: "Nutrition" },
  { key: "gear", label: "Gear" },
  { key: "apparel", label: "Apparel" },
  { key: "apps", label: "Apps" },
] as const;

export default function IndependentShopPage() {
  const [category, setCategory] = useState("");
  const [offers, setOffers] = useState<SponsoredOffer[] | null>(null);
  const [error, setError] = useState("");
  const [copied, setCopied] = useState<string | null>(null);

  const load = useCallback(async () => {
    setError("");
    setOffers(null);
    try {
      setOffers(await shopApi.offers(category || undefined));
    } catch (e) {
      setError(e instanceof Error ? e.message : "Couldn't load partner offers");
    }
  }, [category]);

  useEffect(() => {
    void load();
  }, [load]);

  async function open(offer: SponsoredOffer) {
    // Open synchronously so popup blockers allow it, then point it at the counted URL.
    const win = window.open("about:blank", "_blank", "noopener=no");
    let url = offer.destination_url;
    try {
      url = (await shopApi.click(offer.id)).destination_url || url;
    } catch {
      /* counting is best-effort */
    }
    if (!url.startsWith("https://")) {
      win?.close();
      return;
    }
    if (win) {
      win.opener = null;
      win.location.href = url;
    } else {
      window.location.href = url;
    }
  }

  async function copy(code: string) {
    try {
      await navigator.clipboard.writeText(code);
      setCopied(code);
      setTimeout(() => setCopied(null), 2000);
    } catch {
      /* clipboard unavailable */
    }
  }

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-[var(--text)]">Shop</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">
          Hand-picked deals from our partners. You buy on their store — REPSI never takes your payment.
        </p>
      </div>

      <div role="tablist" aria-label="Offer categories" className="flex gap-2 overflow-x-auto pb-1">
        {CATEGORIES.map(({ key, label }) => (
          <button
            key={key || "all"}
            role="tab"
            aria-selected={category === key}
            onClick={() => setCategory(key)}
            className={cn(
              "shrink-0 rounded-lg border px-4 py-1.5 text-sm font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]",
              category === key
                ? "border-[var(--primary)] bg-[var(--primary)] text-[var(--primary-foreground)]"
                : "border-[var(--border)] text-[var(--text-secondary)] hover:text-[var(--text)]",
            )}
          >
            {label}
          </button>
        ))}
      </div>

      {error ? (
        <Card className="flex flex-col items-center gap-3 p-10 text-center">
          <p className="text-sm text-[var(--text-secondary)]">{error}</p>
          <Button variant="outline" onClick={() => void load()}>
            <RefreshCw className="mr-2 h-4 w-4" aria-hidden /> Retry
          </Button>
        </Card>
      ) : offers === null ? (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3" aria-busy="true">
          {[0, 1, 2].map((i) => (
            <div key={i} className="h-72 animate-pulse rounded-2xl bg-[var(--surface-secondary)]" />
          ))}
        </div>
      ) : offers.length === 0 ? (
        <Card className="flex flex-col items-center gap-3 p-10 text-center">
          <ShoppingBag className="h-8 w-8 text-[var(--text-muted)]" aria-hidden />
          <p className="text-sm text-[var(--text-secondary)]">No partner offers here yet. Check back soon.</p>
        </Card>
      ) : (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {offers.map((o) => (
            <Card key={o.id} className="flex flex-col overflow-hidden p-0">
              {o.image_url?.startsWith("https://") && (
                // eslint-disable-next-line @next/next/no-img-element -- partner images are arbitrary external hosts
                <img src={o.image_url} alt="" className="aspect-video w-full object-cover" loading="lazy" />
              )}
              <div className="flex flex-1 flex-col gap-2 p-5">
                <p className="text-xs tracking-wide text-[var(--text-muted)]">{o.disclosure}</p>
                <h2 className="text-base font-semibold text-[var(--text)]">{o.title}</h2>
                <p className="text-sm text-[var(--text-secondary)]">{o.partner_name}</p>
                {o.description && <p className="text-sm text-[var(--text-secondary)]">{o.description}</p>}
                <div className="mt-auto flex items-center justify-between gap-2 pt-3">
                  {o.price_label ? <span className="font-semibold text-[var(--text)]">{o.price_label}</span> : <span />}
                  {o.coupon_code && (
                    <button
                      onClick={() => void copy(o.coupon_code!)}
                      className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--primary-soft)] px-2.5 py-1 text-xs font-bold text-[var(--primary)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]"
                      aria-label={`Copy coupon code ${o.coupon_code}`}
                    >
                      <Ticket className="h-3.5 w-3.5" aria-hidden />
                      {copied === o.coupon_code ? "Copied" : o.coupon_code}
                    </button>
                  )}
                </div>
                <Button className="mt-2 w-full" onClick={() => void open(o)}>
                  Visit store <ExternalLink className="ml-2 h-4 w-4" aria-hidden />
                </Button>
              </div>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}
