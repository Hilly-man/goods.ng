"use client";

import { Clock } from "lucide-react";
import clsx from "clsx";
import type { Feature } from "@/lib/features";

const COPY: Record<Feature, { title: string; body: string }> = {
  checkout: {
    title: "Protected Checkout is coming soon",
    body: "Soon you'll pay through Goods.ng and your money will be held until you confirm delivery. Until then, chat with the seller here, inspect the item in person before you pay, meet in a public place and never pay in advance.",
  },
  flex: {
    title: "Goods Flex is coming soon",
    body: "Paying in instalments opens once our licensed lending partner is live. Here is how it will work.",
  },
  payouts: {
    title: "Seller payouts are coming soon",
    body: "Withdrawals to your bank account open together with Protected Checkout. Nothing is held in your wallet until then.",
  },
  premium: {
    title: "Premium plans are coming soon",
    body: "You'll be able to upgrade once online payments are live. Everything else on your store works today.",
  },
  promotions: {
    title: "Paid promotions are coming soon",
    body: "TOP and Boost packages open once online payments are live.",
  },
};

export function ComingSoonPill({ className }: { className?: string }) {
  return (
    <span className={clsx("inline-flex items-center gap-1 rounded-full bg-amber-100 px-2 py-0.5 text-xs font-semibold text-amber-800", className)}>
      <Clock className="size-3" /> Coming soon
    </span>
  );
}

export function ComingSoonNotice({ feature, className, compact }: { feature: Feature; className?: string; compact?: boolean }) {
  const c = COPY[feature];
  return (
    <div role="status" className={clsx("rounded-xl bg-amber-50 p-3.5 text-sm text-amber-900 ring-1 ring-amber-200", className)}>
      <p className="flex items-center gap-2 font-semibold"><Clock className="size-4 shrink-0" /> {c.title}</p>
      {!compact && <p className="mt-1 text-amber-900/90">{c.body}</p>}
    </div>
  );
}
