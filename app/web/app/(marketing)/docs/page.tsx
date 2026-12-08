import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { FadeIn } from "@/components/ui/fade-in";
import { GuideHub } from "@/features/guides/guide-hub";

export default function Page() {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased flex flex-col">
      <MarketingNav />
      
      <main className="flex-1 flex flex-col items-center justify-center py-32 px-6 text-center relative overflow-hidden">
        {/* Soft background glow */}
        <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[600px] bg-[var(--primary-soft)]/70 rounded-full blur-[100px] pointer-events-none -z-10" />
        
        <FadeIn>
          <h1 className="text-4xl sm:text-5xl lg:text-6xl font-black tracking-tight text-[var(--text)] mb-6">
            Documentation
          </h1>
          <p className="text-lg sm:text-xl text-[var(--text-muted)] max-w-2xl mx-auto leading-relaxed">
            Step-by-step guides for gym owners, trainers and members. Pick yours.
          </p>
          <GuideHub />
        </FadeIn>
      </main>

      <MarketingFooter />
    </div>
  );
}
