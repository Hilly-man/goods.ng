"use client";

import { useState } from "react";
import clsx from "clsx";
import { Check, ShieldCheck, Sparkles } from "lucide-react";
import { Alert, Button, Modal, Spinner } from "./ui";
import { errorMessage, http } from "@/lib/api";
import { useApi } from "@/lib/hooks";
import { date, naira } from "@/lib/format";
import type { PromotionOptions, PromotionPackage } from "@/lib/types";
import { useFeatures } from "@/lib/features";
import { ComingSoonNotice } from "./coming-soon";

const FREE = "free";
const TIER_ORDER = ["top", "premium"] as const;

/**
 * Promote one listing. The server decides the menu (GET /promotions/options):
 * - Premium seller with free features left → only "Feature free" (a 7-day Boost Premium).
 * - Premium seller with none left → Boost Premium at member prices.
 * - Everyone else → TOP and Boost Premium at list prices, each in several lengths.
 * The client only ever sends a package code; prices are applied server-side.
 */
export function PromoteDialog({ product, onClose, onDone }: {
  product: { id: string; title: string; is_featured?: boolean };
  onClose: () => void;
  onDone?: () => void;
}) {
  const { data, error } = useApi<PromotionOptions>("/promotions/options");
  const [tierPick, setTierPick] = useState("");
  const [codePick, setCodePick] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const { live, comingSoon } = useFeatures();
  const [err, setErr] = useState<string | null>(null);

  const credits = data?.credits;
  const hasCredits = !!credits?.premium && credits.remaining > 0;
  const freeOffer = hasCredits && !product.is_featured;
  const groups = TIER_ORDER
    .map((tier) => ({ tier, items: (data?.packages ?? []).filter((p) => p.tier === tier) }))
    .filter((g) => g.items.length);
  const tier = tierPick || (freeOffer ? FREE : groups[0]?.tier ?? "");
  const free = tier === FREE;
  const chosen = (g: { tier: string; items: PromotionPackage[] }) =>
    g.items.find((p) => p.code === codePick[g.tier]) ?? g.items[0];
  const group = groups.find((g) => g.tier === tier);
  const pkg = group ? chosen(group) : undefined;

  async function go() {
    setBusy(true);
    setErr(null);
    try {
      if (free) {
        await http.post("/subscriptions/feature-listing", { product_id: product.id, days: credits!.days });
        onDone?.();
        onClose();
        return;
      }
      if (!pkg) return;
      const res = await http.post<{ authorization_url: string }>("/promotions", { product_id: product.id, package_code: pkg.code });
      window.location.assign(res.authorization_url);
    } catch (e) {
      setErr(errorMessage(e));
      setBusy(false);
    }
  }

  const card = (key: string, head: React.ReactNode, body: React.ReactNode, price: React.ReactNode) => {
    const active = tier === key;
    return (
      <div key={key} role="radio" aria-checked={active} tabIndex={0}
        onClick={() => setTierPick(key)} onKeyDown={(e) => (e.key === "Enter" || e.key === " ") && setTierPick(key)}
        className={clsx("cursor-pointer rounded-xl border p-3 transition",
          active ? "border-brand-600 bg-brand-50 ring-2 ring-brand-600/15" : "border-line hover:border-brand-300")}>
        <div className="flex items-start gap-3">
          <span className={clsx("mt-0.5 grid size-5 shrink-0 place-items-center rounded-full border",
            active ? "border-brand-600 bg-brand-600 text-white" : "border-line")}>
            {active && <Check className="size-3" />}
          </span>
          <span className="min-w-0 flex-1">{head}</span>
          <span className="shrink-0 text-right text-sm">{price}</span>
        </div>
        <div className="mt-1 pl-8">{body}</div>
      </div>
    );
  };

  const badge = (t: string) => (
    <span className={clsx("rounded px-1.5 py-0.5 text-[10px] font-bold uppercase tracking-wide",
      t === "premium" ? "bg-brand-700 text-white" : "bg-accent-500 text-ink")}>{t === "premium" ? "Premium" : "TOP"}</span>
  );

  return (
    <Modal
      open
      onClose={onClose}
      title="Promote this listing"
      size="lg"
      footer={
        <div className="flex flex-wrap items-center justify-between gap-3">
          <span className="text-xs text-muted">
            {free ? "Included in your Premium plan" : pkg?.member ? "Premium member price · one-off payment" : "One-off payment · no subscription"}
          </span>
          <div className="flex gap-2">
            <Button variant="ghost" onClick={onClose}>Cancel</Button>
            {(free || (pkg && live("promotions"))) && (
              <Button onClick={go} loading={busy}>
                {free ? `Feature free for ${credits!.days} days` : `Pay ${naira(pkg!.price)}`}
              </Button>
            )}
          </div>
        </div>
      }
    >
      {!free && comingSoon("promotions") && <ComingSoonNotice feature="promotions" className="mb-3" />}
      <p className="text-sm text-muted">
        Give <b className="text-ink">{product.title}</b> more visibility.{" "}
        {credits?.premium
          ? <>Your Premium plan includes {credits.quota} free featured listing{credits.quota === 1 ? "" : "s"} each period, and Premium prices on anything extra.</>
          : <>Only this listing is promoted — no monthly plan needed.</>}
      </p>
      {credits?.premium && !hasCredits && (
        <Alert tone="info">
          You&apos;ve used all {credits.quota} free featured listings for this period
          {credits.period_end ? <> — they renew on {date(credits.period_end)}</> : null}. Extra boosts are at your member price.
        </Alert>
      )}
      {hasCredits && product.is_featured && (
        <Alert tone="info">This listing is already featured. Use your {credits!.remaining} free feature{credits!.remaining === 1 ? "" : "s"} on another listing.</Alert>
      )}
      {(err || error) && <Alert tone="bad">{err || error}</Alert>}

      {!data ? (
        <div className="grid place-items-center py-8"><Spinner className="size-6" /></div>
      ) : (
        <div className="space-y-2" role="radiogroup" aria-label="Promotion options">
          {freeOffer && card(FREE, (
            <span className="flex flex-wrap items-center gap-2">
              <b className="inline-flex items-center gap-1"><Sparkles className="size-4 text-accent-600" />Feature free</b>
              <span className="rounded bg-accent-500 px-1.5 py-0.5 text-[10px] font-bold uppercase tracking-wide text-ink">Premium perk</span>
            </span>
          ), (
            <p className="text-xs text-muted">
              A full Boost Premium for {credits!.days} days: top placement, sponsored slots, Premium badge and a daily bump.
              Uses 1 of your {credits!.remaining} remaining free feature{credits!.remaining === 1 ? "" : "s"}.
            </p>
          ), <b>Free</b>)}

          {groups.map((g) => {
            const sel = chosen(g);
            return card(g.tier, (
              <span className="flex flex-wrap items-center gap-2"><b>{sel.name}</b>{badge(g.tier)}</span>
            ), (
              <>
                <p className="text-xs text-muted">{sel.tagline}</p>
                <div className="mt-2 flex flex-wrap gap-1.5" role="group" aria-label={`${sel.name} length`}>
                  {g.items.map((p) => {
                    const on = p.code === sel.code;
                    return (
                      <button key={p.code} type="button" aria-pressed={on}
                        onClick={(e) => { e.stopPropagation(); setTierPick(g.tier); setCodePick({ ...codePick, [g.tier]: p.code }); }}
                        className={clsx("rounded-lg border px-2.5 py-1.5 text-left text-xs leading-tight transition",
                          on ? "border-brand-700 bg-brand-700 text-white" : "border-line bg-white hover:border-brand-300")}>
                        <span className="block font-semibold">{p.days} days</span>
                        <span className={on ? "text-white/85" : "text-muted"}>{naira(p.price)}</span>
                      </button>
                    );
                  })}
                </div>
              </>
            ), (
              <>
                <b className="block">{naira(sel.price)}</b>
                {sel.member && sel.list_price && sel.list_price !== sel.price && (
                  <span className="block text-[11px] text-muted"><s>{naira(sel.list_price)}</s> · member price</span>
                )}
              </>
            ));
          })}
          {hasCredits && <p className="text-xs text-muted">Paid boosts at your member price become available once you&apos;ve used your free features.</p>}
        </div>
      )}

      <p className="flex items-center gap-1.5 text-xs text-muted">
        <ShieldCheck className="size-3.5 text-brand-700" />
        {free ? "Your listing is boosted straight away." : "The promotion starts as soon as your payment is confirmed."}
      </p>
    </Modal>
  );
}
