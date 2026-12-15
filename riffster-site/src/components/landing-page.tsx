import { DownloadSection } from "@/components/download-section";
import { Hero } from "@/components/hero";
import { InstrumentsSection } from "@/components/instruments-section";
import { NecksSection } from "@/components/necks-section";
import { PracticeSection } from "@/components/practice-section";
import { ScoringSection } from "@/components/scoring-section";
import { SiteFooter } from "@/components/site-footer";
import { SiteHeader } from "@/components/site-header";
import { SongsSection } from "@/components/songs-section";

/** The whole page, top to bottom. Each section is its own file. */
export function LandingPage() {
  return (
    <>
      <SiteHeader />
      <main>
        <Hero />
        <InstrumentsSection />
        <ScoringSection />
        <SongsSection />
        <PracticeSection />
        <NecksSection />
        <DownloadSection />
      </main>
      <SiteFooter />
    </>
  );
}
