import Image from "next/image";

type AppStillProps = {
  /** The picture in /public/media, without its ending. */
  name: string;
  width: number;
  height: number;
  /** What the picture shows, for someone who cannot see it. */
  alt: string;
};

/** A still of one page of the app, framed like the clips. */
export function AppStill({ name, width, height, alt }: AppStillProps) {
  return (
    <div className="overflow-hidden rounded-3xl border border-line shadow-[0_40px_100px_rgba(0,0,0,0.6)]">
      <Image
        src={`/media/${name}.png`}
        width={width}
        height={height}
        alt={alt}
        // How wide the picture is shown. The browser uses it to fetch a
        // copy about that size, and not the full-size file.
        sizes="(min-width: 1024px) 600px, 100vw"
        className="h-auto w-full"
      />
    </div>
  );
}
