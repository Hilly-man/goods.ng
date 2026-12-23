import type { Metadata } from "next";
import Link from "next/link";
import { ProsePage } from "@/components/prose";
import { ogImageUrl, pageMetadata } from "@/lib/seo";
import { getComingSoon } from "@/lib/server-features";
import { ComingSoonNotice } from "@/components/coming-soon";

export const metadata: Metadata = pageMetadata({
  title: "How Goods.ng works",
  description:
    "How to find items, chat with verified sellers and buy safely on Goods.ng, and how Protected Checkout and Goods Flex work.",
  path: "/how-it-works",
  image: ogImageUrl({
    eyebrow: "How it works",
    title: "Find, chat and buy safely",
    subtitle: "Verified sellers, in-app chat and safe meet-ups.",
    badge: "Guide",
  }),
  keywords: ["how Goods.ng works", "protected checkout steps", "buy safely in Nigeria", "marketplace guide"],
});

export default async function Page() {
  const off = await getComingSoon();
  const checkout = !off.has("checkout");
  const flex = !off.has("flex");
  return (
    <ProsePage title="How Goods.ng works" intro={checkout
      ? "Buy fully protected, pay in instalments, or arrange directly with the seller. Here's how each works."
      : "Find what you need, chat with verified sellers in the app, and meet to inspect and pay. Protected Checkout and Goods Flex are coming soon."}>
      {!checkout && (
        <>
          <h2>Buying on Goods.ng today</h2>
          <ol>
            <li>Verify your email and phone, then search for what you need. Look for the <strong>Verified</strong> badge: our team has checked the seller&apos;s ID or business registration.</li>
            <li>Tap <strong>Chat with seller</strong> to ask questions, agree a price and arrange where to meet. Keep the conversation on Goods.ng.</li>
            <li>Meet in a busy, public place and inspect the item properly.</li>
            <li><strong>Only pay once you&apos;re happy with the item.</strong> Never pay in advance, never share your OTP, and ignore &quot;payment screenshots&quot;. Our staff will never ask you for money.</li>
            <li>Something feels wrong? Tap <strong>Report</strong> on the listing or in the chat, and our moderators will check it.</li>
          </ol>
          <p>Goods.ng doesn&apos;t handle payments yet, so a deal you pay for directly is between you and the seller. Protected Checkout, described below, will change that.</p>
        </>
      )}
      <h2>{checkout ? "Option A — Protected Checkout (recommended)" : "Coming soon — Protected Checkout"}</h2>
      {!checkout && <ComingSoonNotice feature="checkout" compact className="not-prose my-3" />}
      <ol>
        <li>Verify your email and phone, then find an item and tap <strong>Buy with Protected Checkout</strong> (or make an offer first).</li>
        <li>Review the item, seller, delivery option and protection fee. Everything is shown before you pay.</li>
        <li>Pay by card or bank transfer through our licensed payment partner. Goods.ng confirms the payment directly with the provider — never from screenshots.</li>
        <li>Your funds are safeguarded by our escrow partner. The seller is notified and prepares your order.</li>
        <li>The seller dispatches and adds tracking details. You follow progress in <Link href="/orders">My orders</Link>. When the order is marked delivered you receive a <strong>6-digit delivery PIN</strong>.</li>
        <li>Inspect the item, share the PIN at handover and tap <strong>Confirm receipt</strong>. The seller cannot mark delivery without the PIN or a verified carrier event.</li>
        <li>Something wrong? Open a dispute before confirming, or within 24 hours after confirming. Funds stay safeguarded or on hold while our team reviews.</li>
      </ol>
      <p>If you don&apos;t confirm or raise a dispute within 3 days of delivery, funds are released automatically. Released seller earnings then clear for 24 hours before they can be withdrawn.</p>

      {checkout && <>
      <h2>Option B — Direct contact or outside payment</h2>
      <p>Sellers can be reached on WhatsApp, by phone or in-app chat, and some listings let you arrange delivery directly with the seller. If you agree a deal and pay the seller outside Goods.ng, that transaction is <strong>not covered by escrow protection or our dispute process</strong>. You will always see a warning and must confirm it before proceeding. Integrated courier partners are coming soon; private couriers are arranged by the seller.</p>
      </>}

      <h2>{flex ? "Option C — Goods Flex (pay small-small)" : "Coming soon — Goods Flex (pay small-small)"}</h2>
      {!flex && <ComingSoonNotice feature="flex" compact className="not-prose my-3" />}
      <p>On eligible listings, choose Goods Flex to pay <strong>40% of the item price today</strong> and spread the remaining <strong>60% over 3 or 6 months</strong>. A financing charge of <strong>3% per month on the financed balance</strong> applies; the exact down payment, total and schedule are shown before you accept.</p>
      <ul>
        <li>Set up your Flex profile: verified phone and email, BVN, read-only bank connection and a guarantor who consents by SMS.</li>
        <li>Your credit limit comes from six months of bank transactions and your verification level, subject to the lending partner&apos;s approval.</li>
        <li>Only one Flex plan can run at a time. Pay instalments from the Goods Flex page before each due date.</li>
        <li>The seller opts in per listing and is paid the down-payment share after delivery, then the financed balance in monthly instalments as you pay.</li>
      </ul>
      <p>See <Link href="/flex/about">Goods Flex</Link> for the full terms and <Link href="/seller/flex-terms">seller terms</Link>.</p>

      <h2>Negotiating</h2>
      {!checkout ? (
        <p>Listings marked <strong>Negotiable</strong> are open to offers: agree a price with the seller in the chat. In-app offers, where the agreed price carries into checkout, open with Protected Checkout.</p>
      ) : <p>On negotiable listings, tap <strong>Make an offer</strong>. The seller can accept, decline or counter, and you can counter back. Offers expire after 48 hours. Once accepted, you have 24 hours to check out at the agreed price. The public listing price never changes.</p>}
    </ProsePage>
  );
}
