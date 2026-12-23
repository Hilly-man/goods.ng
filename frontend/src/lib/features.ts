"use client";

import { useEffect, useState } from "react";
import { http } from "./api";

/** Features the API has switched off for now (COMING_SOON on the backend). */
export type Feature = "checkout" | "flex" | "payouts" | "premium" | "promotions";
type Features = { coming_soon: Feature[]; labels: Record<Feature, string> };

let cached: Features | null = null;
let pending: Promise<Features> | null = null;

function load(): Promise<Features> {
  pending ??= http.get<Features>("/features")
    .catch(() => ({ coming_soon: [], labels: {} as Features["labels"] })) // older API: everything is live
    .then((f) => (cached = f));
  return pending;
}

/**
 * `live(feature)` is false while the feature is coming soon, and also while the list is loading,
 * so money buttons never flash on and then disappear. Check `loaded` to tell the two apart.
 */
export function useFeatures() {
  const [f, setF] = useState<Features | null>(cached);
  useEffect(() => {
    if (!cached) load().then(setF);
  }, []);
  return {
    loaded: f !== null,
    live: (feature: Feature) => f !== null && !f.coming_soon.includes(feature),
    comingSoon: (feature: Feature) => f !== null && f.coming_soon.includes(feature),
  };
}
