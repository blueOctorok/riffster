import { NeckPicker } from "@/components/neck-picker";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

export function NecksSection() {
  return (
    <section id="necks" className="scroll-mt-24 bg-room-deep py-24 sm:py-32">
      <div className="mx-auto w-full max-w-6xl px-6">
        <Reveal>
          <SectionHeading eyebrow="The board" title="Pick your wood." centered>
            The neck comes in three. Try them.
          </SectionHeading>
        </Reveal>
        <Reveal className="mt-14">
          <NeckPicker />
        </Reveal>
      </div>
    </section>
  );
}
