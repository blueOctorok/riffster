import { BrandMark } from "@/components/brand-mark";
import { DownloadButton } from "@/components/download-button";

const links = [
  { href: "#scoring", label: "Scoring" },
  { href: "#songs", label: "Songs" },
  { href: "#practice", label: "Practice" },
  { href: "#build", label: "Build" },
  { href: "#create", label: "Create" },
];

export function SiteHeader() {
  return (
    <header className="sticky top-0 z-40 border-b border-white/5 bg-room/85 backdrop-blur-xl">
      <div className="mx-auto flex h-16 w-full max-w-6xl items-center justify-between px-6">
        <a
          href="#top"
          className="flex items-center gap-2.5 font-serif text-[1.7rem] leading-none text-cream"
        >
          <BrandMark size={34} />
          Riffster
        </a>
        <nav aria-label="Sections" className="hidden items-center gap-6 md:flex lg:gap-8">
          {links.map((link) => (
            <a
              key={link.href}
              href={link.href}
              className="text-sm text-quiet transition-colors hover:text-cream"
            >
              {link.label}
            </a>
          ))}
        </nav>
        <DownloadButton size="small" />
      </div>
    </header>
  );
}
