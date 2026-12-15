import { PluckStrings } from "@/components/pluck-strings";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

export function InstrumentsSection() {
  return (
    <section id="instruments" className="scroll-mt-24 bg-room-deep py-24 sm:py-32">
      <div className="mx-auto w-full max-w-6xl px-6">
        <Reveal>
          <SectionHeading eyebrow="Guitar and bass" title="Six strings or four." centered>
            Each has its own neck, its own range, and the whole app. Pick
            one and pluck a string.
          </SectionHeading>
        </Reveal>
      </div>
      <Reveal className="mt-12">
        <PluckStrings />
      </Reveal>
    </section>
  );
}
