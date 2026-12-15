import { Reveal } from "@/components/reveal";

export type FeaturePoint = { title: string; body: string };

type FeaturePointsProps = {
  points: FeaturePoint[];
  /** One under the other, for a list beside a picture. Otherwise side by side. */
  stacked?: boolean;
};

/** A few short points, each a title and a sentence or two. */
export function FeaturePoints({ points, stacked = false }: FeaturePointsProps) {
  return (
    <div className={stacked ? "space-y-7" : "grid gap-10 sm:grid-cols-3"}>
      {points.map((point, index) => (
        <Reveal key={point.title} delayMs={index * 100}>
          <h3 className="font-serif text-2xl text-cream">{point.title}</h3>
          <p className="mt-3 leading-7 text-soft">{point.body}</p>
        </Reveal>
      ))}
    </div>
  );
}
