import clsx from "clsx";
import { naira } from "@/lib/format";
import type { Money } from "@/lib/types";

/** Price slash: the old price crossed out, with the saving as a badge. Renders nothing unless discounted. */
export function SlashedPrice({ was, percent, className, badge = true }: {
  was: Money | null | undefined; percent: number | null | undefined; className?: string; badge?: boolean;
}) {
  if (!was || !percent) return null;
  return (
    <span className={clsx("inline-flex items-center gap-1.5 whitespace-nowrap", className)}>
      <s className="font-normal text-muted"><span className="sr-only">Was </span>{naira(was)}</s>
      {badge && <span className="rounded bg-red-600 px-1 py-px text-[10px] font-bold leading-4 text-white">−{percent}%</span>}
    </span>
  );
}
