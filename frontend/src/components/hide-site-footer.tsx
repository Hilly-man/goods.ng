"use client";

import { useEffect } from "react";

/**
 * Hides the site footer while the page that renders this is actually on screen. An effect (not a CSS `:has()`
 * match) is used because Next.js keeps visited pages mounted but hidden: a CSS rule kept matching the hidden
 * sign-in screen and left the footer off on every page after logging in. Effects are cleaned up when hidden.
 */
export function HideSiteFooter() {
  useEffect(() => {
    document.body.classList.add("hide-site-footer");
    return () => document.body.classList.remove("hide-site-footer");
  }, []);
  return null;
}
