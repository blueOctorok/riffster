import { AppStill } from "@/components/app-still";
import { FeaturePoints, type FeaturePoint } from "@/components/feature-points";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

const ways: FeaturePoint[] = [
  {
    title: "Play what it comes with",
    body: "Eighteen songs ship with the app: originals written for Riffster and a few very old tunes. Each has an Easy, a Medium, and a Hard, and the Library keeps your best score on every one.",
  },
  {
    title: "Open a file",
    body: "Guitar Pro and MusicXML files open as they were written. Choose the part you want. A bass part is played on bass and a guitar part on guitar.",
  },
  {
    title: "Paste a tab",
    body: "Copy a tab typed as text and paste it in. Six lines is a guitar and four is a bass, and its hammer-ons, slides, and bends come through.",
  },
  {
    title: "Make your own",
    body: "Build one by hand, or describe one and have the AI write it. Both are further down this page.",
  },
];

export function SongsSection() {
  return (
    <section id="songs" className="scroll-mt-24 py-24 sm:py-32">
      <div className="mx-auto grid w-full max-w-6xl items-center gap-14 px-6 lg:grid-cols-[1fr_1.1fr]">
        <div>
          <Reveal>
            <SectionHeading eyebrow="Songs" title="Four ways to put a song on the stage.">
              However it arrives, a song becomes the same thing: notes on the
              neck, scored as you play them.
            </SectionHeading>
          </Reveal>
          <div className="mt-10">
            <FeaturePoints points={ways} stacked />
          </div>
        </div>
        <Reveal delayMs={120}>
          <AppStill
            name="library"
            width={1596}
            height={1022}
            alt="The Riffster Library on bass: the songs that ship with the app, each with its best score."
          />
          <p className="mt-6 leading-7 text-soft">
            <strong className="font-semibold text-cream">Your songs follow you.</strong>{" "}
            Sign in with your email, and a song you opened, built, or asked
            for is kept with your account. Install the app again and it
            comes back.
          </p>
        </Reveal>
      </div>
    </section>
  );
}
