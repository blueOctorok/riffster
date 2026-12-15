import Image from "next/image";

import { FeaturePoints, type FeaturePoint } from "@/components/feature-points";
import { LoopVideo } from "@/components/loop-video";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

/** The app colors each note by the finger that frets it. */
const fingers = [
  { name: "Index", color: "bg-finger-index" },
  { name: "Middle", color: "bg-finger-middle" },
  { name: "Ring", color: "bg-finger-ring" },
  { name: "Pinky", color: "bg-finger-pinky" },
];

const points: FeaturePoint[] = [
  {
    title: "On guitar, a chord book",
    body: "Open a group, such as open chords, barre, or sevenths, and drag a grip into the lane. Single notes come from a neck you click.",
  },
  {
    title: "On bass, pattern cards",
    body: "Pick a root and tap a pattern: root and fifth, root and octave, an arpeggio, a walk up, a pentatonic box. Each tap drops in one bar.",
  },
  {
    title: "It is a song, and it is kept",
    body: "Name it and save it. Give it a band by picking a feel and typing the chords. Open it again later and carry on writing.",
  },
];

export function BuildSection() {
  return (
    <section id="build" className="scroll-mt-24 py-24 sm:py-32">
      <div className="mx-auto w-full max-w-6xl px-6">
        <Reveal>
          <SectionHeading eyebrow="Build" title="Write your own, a bar at a time." centered>
            Build is a lane with bar lines. Put chords and notes in it, press
            Space, and play what you wrote, scored like any other song, with
            every finger shown.
          </SectionHeading>
        </Reveal>
        <Reveal className="mt-14">
          <div className="overflow-hidden rounded-[1.5%/5.4%] shadow-[0_40px_100px_rgba(0,0,0,0.6)]">
            <LoopVideo
              name="guitar-changes"
              width={1812}
              height={504}
              label="Guitar chords scrolling along a rosewood neck toward the playhead, each chord named above its notes."
              className="block h-auto w-full"
            />
          </div>
        </Reveal>
        <Reveal className="mt-6">
          {/*
            The picture is the chord book as the app draws it, with the app's
            dark room behind the cards. `mix-blend-lighten` keeps whichever
            is lighter, the picture or the panel under it, so that dark
            backdrop drops out and only the paper cards show.
          */}
          <div className="rounded-3xl border border-line bg-[#1d1a16] p-[1.2%]">
            <Image
              src="/media/chord-book-row.png"
              width={2016}
              height={342}
              alt="Chord cards from the Riffster chord book: G, C, D, E, E minor, and A, each with its finger positions."
              className="h-auto w-full mix-blend-lighten"
            />
          </div>
        </Reveal>
        <Reveal className="mt-8">
          <ul className="flex flex-wrap items-center justify-center gap-x-7 gap-y-3 text-sm text-quiet">
            {fingers.map((finger) => (
              <li key={finger.name} className="flex items-center gap-2.5">
                <span aria-hidden className={`size-3 rounded-full ${finger.color}`} />
                {finger.name}
              </li>
            ))}
          </ul>
        </Reveal>
        <div className="mt-16">
          <FeaturePoints points={points} />
        </div>
      </div>
    </section>
  );
}
