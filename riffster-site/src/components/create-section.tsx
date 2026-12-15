import { AppStill } from "@/components/app-still";
import { FeaturePoints, type FeaturePoint } from "@/components/feature-points";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

const asks: FeaturePoint[] = [
  {
    title: "Start from nothing",
    body: "A lick, a riff, an exercise, or a whole song. Pick the key, the tempo, the level, and the feel, and add a line about the sound you want.",
  },
  {
    title: "Or from the song you have open",
    body: "Ask for more bars on the end, an easier version, a harder one, or a variation. On bass, ask for a bass line under the song's chords.",
  },
  {
    title: "Or from your misses",
    body: "After a run, ask for an exercise written from the bars you missed.",
  },
];

export function CreateSection() {
  return (
    <section id="create" className="scroll-mt-24 bg-room-deep py-24 sm:py-32">
      <div className="mx-auto grid w-full max-w-6xl items-center gap-14 px-6 lg:grid-cols-[1.1fr_1fr]">
        <Reveal>
          <AppStill
            name="create-page"
            width={1596}
            height={1022}
            alt="The Create page in Riffster: a choice of lick, riff, exercise, or song, a key, a tempo, a level, a feel, and a line describing the sound."
          />
        </Reveal>
        <div>
          <Reveal delayMs={120}>
            <SectionHeading eyebrow="Create" title="Describe it. The AI writes it.">
              What comes back is written for the instrument in your hands,
              with a band under it. It is checked before you see it: every
              note is on your neck, and every bar adds up.
            </SectionHeading>
          </Reveal>
          <div className="mt-10">
            <FeaturePoints points={asks} stacked />
          </div>
          <Reveal>
            <p className="mt-8 text-sm leading-6 text-quiet">
              Create needs a sign-in, and each account has a set number of
              generations a month. Whatever it writes is kept in your Library
              like any other song.
            </p>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
