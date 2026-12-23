import path from "node:path";
import { expect, test } from "@playwright/test";
import { login } from "./helpers";

const SHOTS = process.env.SHOTS_DIR;

test.use({ viewport: { width: 1280, height: 900 }, isMobile: false, hasTouch: false });

test("admin adds a promo banner with a photo and it shows on the home page", async ({ page }) => {
  const headline = `Detty December deals ${Date.now() % 100000}`;
  await login(page, "admin@goods.ng");
  await page.goto("/admin/banners");
  await expect(page.getByRole("heading", { name: "Home banners" })).toBeVisible();
  await expect(page.getByText("Your money is safeguarded until you confirm delivery").first()).toBeVisible();

  await page.getByRole("button", { name: "New banner" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Small label (optional)").fill("Detty December Sale");
  await dialog.getByLabel("Headline").fill(headline);
  await dialog.getByLabel("Supporting text (optional)").fill("Up to 30% off phones and laptops from verified sellers. Ends 31 December.");
  await dialog.getByLabel("Button text (optional)").fill("Shop the sale");
  await dialog.getByLabel("Opens").fill("/search?q=phones");
  await expect(dialog.getByText(headline)).toBeVisible(); // live preview
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/banner-editor.png` });
  await dialog.getByRole("button", { name: "Add banner" }).click();
  await expect(page.getByText("Banner added")).toBeVisible();

  const card = page.locator("li").filter({ hasText: headline });
  await card.getByRole("button", { name: "Move earlier" }).click();
  await card.getByRole("button", { name: "Move earlier" }).click();
  const [chooser] = await Promise.all([
    page.waitForEvent("filechooser"),
    card.getByRole("button", { name: "Add photo" }).click(),
  ]);
  await chooser.setFiles(path.resolve(__dirname, "../../backend/media/categories/phones-tablets.jpg"));
  await expect(page.getByText("Photo added")).toBeVisible();
  await expect(card.locator("img")).toBeVisible();
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/banner-admin.png`, fullPage: true });

  // Public home page picks it up (the API caches the list for up to a minute; edits clear it).
  await page.goto("/");
  const promo = page.getByRole("region", { name: "Promotions" }).or(page.locator("section, div").filter({ hasText: headline }).first());
  await expect(page.getByText(headline)).toBeVisible();
  await expect(page.getByRole("link", { name: new RegExp(headline) })).toHaveAttribute("href", "/search?q=phones");
  await promo.first().scrollIntoViewIfNeeded();
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/banner-home.png` });

  // Clean up so the demo data stays as it was.
  await page.goto("/admin/banners");
  await page.locator("li").filter({ hasText: headline }).getByRole("button", { name: "Delete" }).click();
  await page.getByRole("dialog").getByRole("button", { name: "Delete" }).click();
  await expect(page.getByText("Banner deleted")).toBeVisible();
  await expect(page.getByText(headline)).toHaveCount(0);
});
