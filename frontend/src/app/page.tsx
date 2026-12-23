import type { Metadata } from "next";
import { Suspense } from "react";
import { DEFAULT_DESCRIPTION, DEFAULT_OG_IMAGE, pageMetadata } from "@/lib/seo";
import { BadgeCheck, CalendarClock, Clock, Handshake, MapPin, MessagesSquare, PackageCheck, ShieldCheck } from "lucide-react";
import { serverGet } from "@/lib/server-api";
import { getComingSoon } from "@/lib/server-features";
import type { Category, HomeBanner, HomeFeed } from "@/lib/types";
import { PromoBanner } from "@/components/promo-banner";
import { ProductGridSkeleton } from "@/components/product-card";
import { ProductCollection } from "@/components/product-collection";
import { ViewToggle } from "@/components/view-toggle";
import { FeaturedCarousel } from "@/components/featured-carousel";
import { AutoCarousel } from "@/components/auto-carousel";
import { CategoryTiles, SectionHeader, SellerTile } from "@/components/sections";
import { CategoryMenu } from "@/components/category-menu";
import { RecommendedForYou } from "@/components/recommended";

export const metadata: Metadata = pageMetadata({
  title: "Goods.ng — Buy. Sell. Trade with Confidence.",
  description: DEFAULT_DESCRIPTION,
  path: "/",
  image: DEFAULT_OG_IMAGE,
  absoluteTitle: true,
});

export default function HomePage() {
  return (
    <>
      <Hero />
      <div className="container-page mt-4 grid gap-6 lg:grid-cols-[280px_1fr]">
        <aside className="relative z-20 hidden lg:block">
          <Suspense fallback={<div className="card skeleton h-[640px]" />}>
            <Categories variant="sidebar" />
          </Suspense>
        </aside>
        <div className="min-w-0 space-y-8">
          <div className="lg:hidden">
            <Suspense fallback={<div className="skeleton h-[500px] rounded-xl" />}>
              <Categories variant="tiles" />
            </Suspense>
          </div>
          <Suspense fallback={<div className="skeleton h-32 rounded-2xl" />}>
            <TrustStrip />
          </Suspense>
          <Suspense fallback={<FeedSkeleton />}>
            <Feed />
          </Suspense>
          <HowItWorks />
        </div>
      </div>
    </>
  );
}

async function Categories({ variant }: { variant: "sidebar" | "tiles" }) {
  const cats = await serverGet<Category[]>("/categories");
  return variant === "sidebar" ? <CategoryMenu categories={cats} /> : <CategoryTiles categories={cats} />;
}

async function Hero() {
  const off = await getComingSoon();
  const checkout = !off.has("checkout");
  const flex = !off.has("flex");
  return (
    <section className="bg-gradient-to-b from-brand-800 to-brand-700 text-white">
      <div className="container-page flex flex-col gap-4 pb-4 pt-3 sm:pb-8 sm:pt-6 md:flex-row md:items-end md:justify-between">
        <div className="max-w-2xl">
          <h1 className="text-xl font-extrabold tracking-tight sm:text-3xl lg:text-4xl">
            Buy. Sell. Trade with <span className="text-accent-400">Confidence.</span>
          </h1>
          <p className="mt-1.5 hidden text-sm text-white/85 sm:block sm:text-base">
            Thousands of listings across Nigeria from verified sellers. Chat and negotiate directly
            {checkout ? ", pay safely with Protected Checkout" : ""}{flex ? ", or spread the cost with Goods Flex" : ""}.
            {!checkout && " Protected Checkout is coming soon."}
          </p>
        </div>
        <div className="hidden flex-wrap gap-2 text-xs font-semibold sm:flex sm:text-sm">
          <Pill icon={<BadgeCheck className="size-4" />}>Verified sellers</Pill>
          <Pill icon={<MessagesSquare className="size-4" />}>Chat in the app</Pill>
          {checkout
            ? <Pill icon={<ShieldCheck className="size-4" />}>Escrow protection</Pill>
            : <Pill icon={<Clock className="size-4" />}>Protected Checkout coming soon</Pill>}
          {flex && <Pill icon={<CalendarClock className="size-4" />}>Pay in instalments</Pill>}
        </div>
      </div>
    </section>
  );
}

function Pill({ icon, children }: { icon: React.ReactNode; children: React.ReactNode }) {
  return <span className="inline-flex items-center gap-1.5 rounded-full bg-white/12 px-3 py-1.5 ring-1 ring-white/20">{icon}{children}</span>;
}

// Shown only if the banners API can't be reached, so the home page never loses its promo row.
const FALLBACK_BANNERS: HomeBanner[] = [
  { id: "buyer-protection", eyebrow: "Buyer Protection", title: "Your money is safeguarded until you confirm delivery",
    body: "Pay with Goods.ng Protected Checkout. If the item doesn't arrive or isn't as described, we step in.",
    cta_label: "Learn how it works", link_url: "/buyer-protection", theme: "forest", image_url: null, sort_order: 0,
    is_active: true, starts_at: null, ends_at: null },
  { id: "goods-flex", eyebrow: "Goods Flex", title: "Buy now, pay in 3 or 6 monthly instalments",
    body: "Pay 40% today, then spread the 60% balance over 3 or 6 months at 3% per month. Financing by our licensed lending partner, subject to approval.",
    cta_label: "Check eligibility", link_url: "/flex/about", theme: "lime", image_url: null, sort_order: 1,
    is_active: true, starts_at: null, ends_at: null },
];

async function TrustStrip() {
  // Promo banners from Admin → Home banners. Two per row from md up, swipeable on phones; auto-advances left.
  const off = await getComingSoon();
  const banners = await serverGet<HomeBanner[]>("/banners").catch(() => FALLBACK_BANNERS.filter(
    (b) => !(b.id === "buyer-protection" && off.has("checkout")) && !(b.id === "goods-flex" && off.has("flex")),
  ));
  if (!banners.length) return null;
  return (
    <AutoCarousel
      label="Promotions"
      arrows={false}
      slideClassName="basis-[86%] md:basis-[calc((100%-0.75rem)/2)]"
    >
      {banners.map((b) => <PromoBanner key={b.id} banner={b} />)}
    </AutoCarousel>
  );
}

async function Feed() {
  const feed = await serverGet<HomeFeed>("/products/feed/home");
  return (
    <>
      {feed.featured.length > 0 && (
        <section>
          <SectionHeader title="Featured listings" sub="Promoted by sellers" href="/search?sort=relevance" />
          <FeaturedCarousel items={feed.featured} />
        </section>
      )}
      <section>
        <SectionHeader title="Trending now" sub="Most viewed and saved this month" href="/search" action={<ViewToggle />} />
        <ProductCollection items={feed.trending.slice(0, 10)} eagerCount={feed.featured.length ? 0 : 4} />
      </section>
      <RecommendedForYou />
      <section>
        <SectionHeader title="Recently listed" sub="Fresh ads from across Nigeria" href="/search?sort=newest" />
        <ProductCollection items={feed.recent.slice(0, 15)} />
      </section>
      {feed.verified_sellers.length > 0 && (
        <section>
          <SectionHeader title="Verified sellers" sub="Identity or business verified by Goods.ng" href="/search?verified=true" />
          {/* One row that scrolls to the left on its own: ~1.4 per view on phones, 2 on tablets, 3 on desktop. */}
          <AutoCarousel label="Verified sellers"
            slideClassName="basis-[72%] sm:basis-[calc((100%-0.75rem)/2)] lg:basis-[calc((100%-1.5rem)/3)] [&>a]:w-full">
            {feed.verified_sellers.map((s) => <SellerTile key={s.id} s={s} />)}
          </AutoCarousel>
        </section>
      )}
    </>
  );
}

/** While Protected Checkout is coming soon: deal in person, safely. */
function HowItWorksForNow() {
  const steps = [
    { icon: MessagesSquare, title: "Find & chat", body: "Search thousands of listings and chat with sellers in the app. Keep the conversation on Goods.ng." },
    { icon: BadgeCheck, title: "Pick verified sellers", body: "Look for the Verified badge: our team has checked the seller's ID or business registration." },
    { icon: MapPin, title: "Meet & inspect", body: "Meet in a safe, public place and check the item properly before any money changes hands." },
    { icon: PackageCheck, title: "Pay on the spot", body: "Only pay once you're happy with the item. Never pay in advance or share your OTP." },
  ];
  return (
    <section className="card p-5 sm:p-6">
      <SectionHeader title="How Goods.ng works" href="/how-it-works" />
      <ol className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {steps.map((s, i) => (
          <li key={s.title} className="flex gap-3">
            <span className="grid size-10 shrink-0 place-items-center rounded-xl bg-brand-50 text-brand-700">
              <s.icon className="size-5" />
            </span>
            <div>
              <p className="text-sm font-semibold">{i + 1}. {s.title}</p>
              <p className="mt-0.5 text-sm text-muted">{s.body}</p>
            </div>
          </li>
        ))}
      </ol>
      <p className="mt-4 flex items-start gap-2 rounded-lg bg-amber-50 p-3 text-xs text-amber-900 ring-1 ring-amber-200">
        <Clock className="mt-0.5 size-4 shrink-0" />
        Protected Checkout is coming soon: you&apos;ll pay through Goods.ng and your money will be held until you confirm
        delivery. Until then, Goods.ng doesn&apos;t handle payments, so follow the steps above.
      </p>
    </section>
  );
}

function FeedSkeleton() {
  return (
    <div className="space-y-3">
      <div className="skeleton h-6 w-40 rounded" />
      <ProductGridSkeleton count={10} />
    </div>
  );
}

async function HowItWorks() {
  const off = await getComingSoon();
  if (off.has("checkout")) return <HowItWorksForNow />;
  const steps = [
    { icon: MessagesSquare, title: "Find & chat", body: "Search thousands of listings, chat with sellers in-app and ask questions." },
    { icon: Handshake, title: "Negotiate", body: "Make an offer. Sellers can accept, decline or counter — the agreed price carries into checkout." },
    { icon: ShieldCheck, title: "Pay protected", body: "Pay through Protected Checkout. Funds are held by our licensed escrow partner." },
    { icon: PackageCheck, title: "Confirm & done", body: "Inspect your item and confirm. Only then is the seller paid. Problems? Open a dispute." },
  ];
  return (
    <section className="card p-5 sm:p-6">
      <SectionHeader title="How Goods.ng works" href="/how-it-works" />
      <ol className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {steps.map((s, i) => (
          <li key={s.title} className="flex gap-3">
            <span className="grid size-10 shrink-0 place-items-center rounded-xl bg-brand-50 text-brand-700">
              <s.icon className="size-5" />
            </span>
            <div>
              <p className="text-sm font-semibold">{i + 1}. {s.title}</p>
              <p className="mt-0.5 text-sm text-muted">{s.body}</p>
            </div>
          </li>
        ))}
      </ol>
      <p className="mt-4 rounded-lg bg-amber-50 p-3 text-xs text-amber-900 ring-1 ring-amber-200">
        Prefer to deal directly? Premium sellers can be reached by WhatsApp or phone. Deals completed outside Goods.ng
        Protected Checkout are not covered by escrow protection or our dispute process.
      </p>
    </section>
  );
}
