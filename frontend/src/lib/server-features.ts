import "server-only";

import { cache } from "react";
import type { Feature } from "./features";
import { API } from "./server-api";

const ALL: Feature[] = ["checkout", "flex", "payouts", "premium", "promotions"];

/**
 * Server-side twin of useFeatures(): which features are switched off ("Coming soon").
 * Cached for a minute and given a short timeout, because info pages that otherwise need no API
 * data call it too. If the API can't be reached, assume the cautious state rather than promising
 * checkout.
 */
export const getComingSoon = cache(async (): Promise<Set<Feature>> => {
  try {
    const res = await fetch(`${API}/api/v1/features`, {
      headers: { Accept: "application/json" },
      next: { revalidate: 60 },
      signal: AbortSignal.timeout(3000),
    });
    if (!res.ok) return new Set(res.status === 404 ? [] : ALL); // 404: an older API, everything live
    const f = (await res.json()) as { coming_soon: Feature[] };
    return new Set(f.coming_soon);
  } catch {
    return new Set(ALL);
  }
});
