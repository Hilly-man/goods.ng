import Link from "next/link";
import clsx from "clsx";
import { ArrowRight, ShieldCheck, Tag, Wallet } from "lucide-react";
import type { HomeBanner } from "@/lib/types";

const THEMES = {
  forest: { box: "bg-gradient-to-br from-brand-700 to-brand-900 text-white", eyebrow: "text-accent-400", body: "text-white/80", icon: "text-white/10" },
  lime: { box: "bg-gradient-to-br from-accent-400 to-accent-500 text-ink", eyebrow: "text-brand-800", body: "text-ink/75", icon: "text-ink/10" },
  light: { box: "bg-white text-ink ring-1 ring-line", eyebrow: "text-brand-700", body: "text-muted", icon: "text-brand-700/10" },
} as const;

function BannerIcon({ link, className }: { link: string; className: string }) {
  if (link.startsWith("/buyer-protection")) return <ShieldCheck className={className} aria-hidden />;
  if (link.startsWith("/flex")) return <Wallet className={className} aria-hidden />;
  return <Tag className={className} aria-hidden />;
}

/** One home page promo banner, as managed in Admin → Home banners. A photo, when set, sits behind a dark scrim. */
export function PromoBanner({ banner: b, preview = false }: { banner: HomeBanner; preview?: boolean }) {
  const t = THEMES[b.theme] ?? THEMES.forest;
  const photo = !!b.image_url;
  const inner = (
    <>
      {photo ? (
        <>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={b.image_url!} alt="" className="absolute inset-0 size-full object-cover" />
          <div className="absolute inset-0 bg-gradient-to-r from-black/75 via-black/45 to-black/10" aria-hidden />
        </>
      ) : (
        <BannerIcon link={b.link_url} className={clsx("absolute -right-4 -top-4 size-32", t.icon)} />
      )}
      <div className="relative">
        {b.eyebrow && <p className={clsx("text-xs font-bold uppercase tracking-wider", photo ? "text-accent-400" : t.eyebrow)}>{b.eyebrow}</p>}
        <h2 className="mt-1 text-lg font-bold sm:text-xl">{b.title}</h2>
        {b.body && <p className={clsx("mt-1 max-w-md text-sm", photo ? "text-white/85" : t.body)}>{b.body}</p>}
        {b.cta_label && (
          <span className="mt-3 inline-flex items-center gap-1 text-sm font-semibold">
            {b.cta_label} <ArrowRight className="size-4 transition group-hover:translate-x-0.5" />
          </span>
        )}
      </div>
    </>
  );
  const cls = clsx("group relative flex h-full flex-col overflow-hidden rounded-2xl p-5",
    photo ? "min-h-44 justify-end bg-brand-900 text-white" : t.box);
  if (preview) return <div className={cls}>{inner}</div>;
  if (b.link_url.startsWith("https://")) {
    return <a href={b.link_url} target="_blank" rel="noopener noreferrer" className={cls}>{inner}</a>;
  }
  return <Link href={b.link_url} className={cls}>{inner}</Link>;
}
