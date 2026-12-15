import type { ReactNode } from "react";

import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

/** The small capitals the app puts over a figure. */
const caption = "text-[0.66rem] font-semibold tracking-[0.14em] text-quiet uppercase";

/** The pages of the app's Practice area. Each one puts a line on the neck. */
const pages = [
  { name: "Scales", body: "Five scales and five arpeggios, up the neck and back." },
  { name: "Chords", body: "Twelve guitar grips, easiest first." },
  { name: "Drills", body: "Six exercises, in any key, at three levels." },
  { name: "Techniques", body: "Thirteen lessons, from hammer-ons to bends." },
  { name: "Find the note", body: "The app names a note. You find it." },
];

/** Four of the thirteen feels the band can play. */
const bandFeels = ["Rock", "Funk", "Reggae", "Swing"];

const tools: { title: string; body: string; visual: ReactNode }[] = [
  {
    title: "Slow it down",
    body: "Drop the speed to half, ten percent at a time. On time still means on time.",
    visual: (
      <div className="flex items-center gap-5 text-quiet">
        <span className="text-2xl">−</span>
        <span className="text-center">
          <span className={`block ${caption}`}>Speed</span>
          <span className="mt-1 block text-2xl font-semibold text-cream">70%</span>
        </span>
        <span className="text-2xl">+</span>
      </div>
    ),
  },
  {
    title: "Loop the hard bar",
    body: "Go round the bars that trip you up. After a run, one click loops the ones you missed.",
    visual: (
      <div className="flex items-center gap-6">
        <svg
          aria-hidden
          viewBox="0 0 24 24"
          className="size-8 text-gold"
          fill="none"
          stroke="currentColor"
          strokeWidth="1.8"
          strokeLinecap="round"
          strokeLinejoin="round"
        >
          <path d="m17 2 4 4-4 4M3 11V9a3 3 0 0 1 3-3h15M7 22l-4-4 4-4m14-1v2a3 3 0 0 1-3 3H3" />
        </svg>
        {[
          ["From", "2"],
          ["To", "3"],
        ].map(([label, bar]) => (
          <span key={label} className="text-center">
            <span className={`block ${caption}`}>{label}</span>
            <span className="mt-1 block text-2xl font-semibold text-cream">{bar}</span>
          </span>
        ))}
      </div>
    ),
  },
  {
    title: "A band behind you",
    body: "Drums, bass, and a second guitar, in thirteen feels, with a cable or an iRig plugged in.",
    visual: (
      <div className="flex flex-wrap justify-center gap-2">
        {bandFeels.map((feel) => (
          <span
            key={feel}
            className="rounded-lg border border-line-strong bg-room-deep px-2.5 py-1 text-sm text-soft"
          >
            {feel}
          </span>
        ))}
      </div>
    ),
  },
];

const keys = [
  { cap: "Space", does: "Play or pause" },
  { cap: "R", does: "Restart" },
  { cap: "L", does: "Loop" },
  { cap: "−", does: "Slower" },
  { cap: "+", does: "Faster" },
];

export function PracticeSection() {
  return (
    <section id="practice" className="scroll-mt-24 py-24 sm:py-32">
      <div className="mx-auto w-full max-w-6xl px-6">
        <Reveal>
          <SectionHeading eyebrow="Practice" title="Something to play, and the tools to get it right." centered>
            No song in mind? Practice has a page for each of these.
          </SectionHeading>
        </Reveal>
        <Reveal className="mt-14">
          <dl className="glass grid gap-x-8 gap-y-6 rounded-3xl p-6 sm:grid-cols-2 sm:p-8 lg:grid-cols-5">
            {pages.map((page) => (
              <div key={page.name}>
                <dt className="text-xs font-semibold tracking-[0.14em] text-gold uppercase">
                  {page.name}
                </dt>
                <dd className="mt-2 text-sm leading-6 text-soft">{page.body}</dd>
              </div>
            ))}
          </dl>
        </Reveal>
        <div className="mt-5 grid gap-5 lg:grid-cols-3">
          {tools.map((tool, index) => (
            <Reveal key={tool.title} delayMs={index * 100} className="h-full">
              <article className="glass h-full rounded-3xl p-6">
                <div className="flex h-28 items-center justify-center rounded-2xl bg-room-deep/70 inset-shadow-sm inset-shadow-black/60">
                  {tool.visual}
                </div>
                <h3 className="mt-6 font-serif text-2xl text-cream">{tool.title}</h3>
                <p className="mt-2 leading-7 text-soft">{tool.body}</p>
              </article>
            </Reveal>
          ))}
        </div>
        <Reveal className="mt-12">
          <ul className="flex flex-wrap items-center justify-center gap-x-8 gap-y-4">
            {keys.map((key) => (
              <li key={key.cap} className="flex items-center gap-3 text-sm text-quiet">
                <kbd className="glass inline-flex h-9 min-w-9 items-center justify-center rounded-lg px-2.5 font-sans font-semibold text-cream">
                  {key.cap}
                </kbd>
                {key.does}
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}
