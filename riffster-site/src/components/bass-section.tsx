import { FeaturePoints, type FeaturePoint } from "@/components/feature-points";
import { PluckStrings } from "@/components/pluck-strings";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

const points: FeaturePoint[] = [
  {
    title: "Drawn for four strings",
    body: "Wider spacing and bigger notes than the guitar view, on strings that get fatter toward the low E.",
  },
  {
    title: "Hears the low end",
    body: "The listener reaches below the open E and up to the 24th fret of the G string.",
  },
  {
    title: "Play the tune, not only the roots",
    body: "Open a file and pick the vocal or the lead guitar part. Riffster moves it onto the bass neck, so the bass carries the melody.",
  },
];

export function BassSection() {
  return (
    <section id="bass" className="scroll-mt-24 bg-room-deep py-24 sm:py-32">
      <div className="mx-auto w-full max-w-6xl px-6">
        <Reveal>
          <SectionHeading eyebrow="Bass first" title="Built from the low E up." centered>
            Riffster started with the bass and treats it as its own
            instrument, not as a guitar with two strings missing. Go on,
            pluck a string.
          </SectionHeading>
        </Reveal>
      </div>
      <Reveal className="mt-14">
        <PluckStrings />
      </Reveal>
      <div className="mx-auto mt-14 w-full max-w-6xl px-6">
        <FeaturePoints points={points} />
      </div>
    </section>
  );
}
