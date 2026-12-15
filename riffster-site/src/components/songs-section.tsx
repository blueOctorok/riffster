import Image from "next/image";
import type { ReactNode } from "react";

import { LoopVideo } from "@/components/loop-video";
import { Reveal } from "@/components/reveal";
import { SectionHeading } from "@/components/section-heading";

/** What Open reads. A tab typed as text is pasted in, so it has no ending. */
const fileKinds = [
  { name: "Guitar Pro", endings: ".gp  .gp3  .gp4  .gp5  .gpx" },
  { name: "MusicXML", endings: ".musicxml  .mxl" },
  { name: "Text tab", endings: "pasted in, or .txt" },
];

/**
 * A still of one page of the app, shown larger than its frame and pinned
 * to its top left corner, so the words on it are big enough to read.
 */
function PageStill({ name, alt }: { name: string; alt: string }) {
  return (
    <Image
      src={`/media/${name}.png`}
      width={1596}
      height={1022}
      alt={alt}
      // About how wide it is drawn. The browser fetches a copy that
      // size, and not the full-size file.
      sizes="(min-width: 1024px) 560px, 160vw"
      className="h-auto w-[160%] max-w-none"
    />
  );
}

const ways: { title: string; body: string; media: ReactNode }[] = [
  {
    title: "Bring the songs you love",
    body: "Open a tab file or paste a tab, choose your part, and play it. Every song you open is kept in your Library with your best score.",
    media: (
      <PageStill
        name="library"
        alt="The Riffster Library: a grid of songs, each with its tempo, its length, and its best score."
      />
    ),
  },
  {
    title: "Build one by hand",
    body: "Drop chords, notes, or bass patterns into a lane, a bar at a time. Add a band, name it, and it is yours to keep.",
    media: (
      <LoopVideo
        name="guitar-changes"
        width={1812}
        height={504}
        label="Guitar chords scrolling along a rosewood neck toward the playhead, each chord named above its notes."
        // The clip is much wider than the card. This keeps the nut and
        // the playhead and lets the right side run off.
        className="size-full object-cover object-left"
      />
    ),
  },
  {
    title: "Have the AI write one",
    body: "Describe a riff, an exercise, or a whole song, and it arrives on your neck with a band under it. Or ask for an easier version of the song you have open.",
    media: (
      <PageStill
        name="create-page"
        alt="The Create page in Riffster: a choice of lick, riff, exercise, or song, a key, a tempo, a level, and a feel."
      />
    ),
  },
];

export function SongsSection() {
  return (
    <section id="songs" className="scroll-mt-24 bg-room-deep py-24 sm:py-32">
      <div className="mx-auto w-full max-w-6xl px-6">
        <Reveal>
          <SectionHeading eyebrow="Songs" title="Bring a song, build one, or ask for one." centered>
            However it arrives, it becomes notes on your neck, scored as you
            play them.
          </SectionHeading>
        </Reveal>
        <div className="mt-14 grid gap-5 lg:grid-cols-3">
          {ways.map((way, index) => (
            <Reveal key={way.title} delayMs={index * 100} className="h-full">
              <article className="glass h-full rounded-3xl p-6">
                <div className="aspect-16/10 overflow-hidden rounded-2xl bg-room-deep inset-shadow-sm inset-shadow-black/60">
                  {way.media}
                </div>
                <h3 className="mt-6 font-serif text-2xl text-cream">{way.title}</h3>
                <p className="mt-2 leading-7 text-soft">{way.body}</p>
              </article>
            </Reveal>
          ))}
        </div>
        <Reveal className="mt-5">
          <dl className="glass grid gap-x-8 gap-y-5 rounded-3xl p-6 sm:grid-cols-3 sm:px-8">
            {fileKinds.map((kind) => (
              <div key={kind.name}>
                <dt className="text-xs font-semibold tracking-[0.14em] text-gold uppercase">
                  {kind.name}
                </dt>
                <dd className="mt-2 font-mono text-sm whitespace-pre-wrap text-soft">
                  {kind.endings}
                </dd>
              </div>
            ))}
          </dl>
        </Reveal>
        <p className="mt-6 text-center text-sm text-quiet">
          Sign in and your songs follow your account. The AI needs a sign-in
          and has a set number of requests a month.
        </p>
      </div>
    </section>
  );
}
