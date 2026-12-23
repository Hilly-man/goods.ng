import type { Metadata } from "next";
import { ProsePage } from "@/components/prose";
import { ogImageUrl, pageMetadata } from "@/lib/seo";
import { getComingSoon } from "@/lib/server-features";
import type { Feature } from "@/lib/features";

export const metadata: Metadata = pageMetadata({
  title: "Frequently asked questions",
  description:
    "Answers about buying safely, verification, delivery, fees and selling on Goods.ng.",
  path: "/faq",
  image: ogImageUrl({
    eyebrow: "Help centre",
    title: "Frequently asked questions",
    subtitle: "Buying safely, verification, fees and selling.",
    badge: "Answers",
  }),
  keywords: ["Goods.ng FAQ", "Protected Checkout questions", "Goods Flex FAQ", "selling on Goods.ng"],
});

type Entry = { q: string; a: string; needs?: Feature; soon?: string };

// `needs`: the answer describes a feature that may be "Coming soon". While it is, `soon` is shown
// instead, or the question is left out if there is no `soon`.
const FAQ: Entry[] = [
  { q: "Is it free to post an ad?", a: "Yes. Listing on Goods.ng is free. Sellers pay a small commission only when an item sells through Protected Checkout.",
    needs: "checkout", soon: "Yes. Listing on Goods.ng is free." },
  { q: "What is Protected Checkout?", a: "A way to pay through Goods.ng where your money is held by our licensed escrow partner until you confirm you received the item as described.",
    needs: "checkout", soon: "Coming soon: a way to pay through Goods.ng where your money is held by our licensed escrow partner until you confirm you received the item as described. Until it launches, Goods.ng doesn't handle payments." },
  { q: "How do I pay for an item right now?", a: "",
    needs: "checkout", soon: "Agree the details with the seller in the chat, meet in a busy public place and inspect the item, then pay the seller directly. Never pay in advance or to \"reserve\" an item. These payments aren't protected by Goods.ng." },
  { q: "Do I need a verified account to buy?", a: "Yes. You need a verified email address and phone number before checkout. It takes a minute from Account settings.",
    needs: "checkout", soon: "You need a verified email address and phone number to chat with sellers safely and, once it launches, to use Protected Checkout. It takes a minute from Account settings." },
  { q: "How much is the protection fee?", a: "1.5% of the item price, capped at ₦5,000. It's shown clearly before you pay.", needs: "checkout" },
  { q: "When does the seller get paid?", a: "For normal Protected Checkout, after you confirm receipt (or automatically after the confirmation window). Released earnings then clear for 24 hours before withdrawal. Withdrawals are reviewed and paid to the seller's bank account; allow at least 24 hours for the transfer.", needs: "checkout" },
  { q: "What is Goods Flex?", a: "Buy now, pay later: pay 40% today and spread the remaining 60% over 3 or 6 months. A financing charge of 3% per month applies to the financed balance. The exact down payment, charge, total and schedule are shown before you accept.",
    needs: "flex", soon: "Coming soon: buy now and pay in 3 or 6 monthly instalments, with financing from our licensed lending partner. We'll announce it when it opens." },
  { q: "Do sellers get the full amount upfront with Goods Flex?", a: "No. The seller opts in per listing and receives the down-payment share after delivery, then the remaining 60% in monthly instalments as the buyer pays. This can take 3 to 6 months. Sellers receive 70% of the financing charge.", needs: "flex" },
  { q: "What if a Goods Flex buyer misses a payment?", a: "Goods.ng and the lending partner remind the buyer and pursue collection through the guarantor, but unpaid instalments are not released to the seller. Goods.ng does not guarantee the unpaid balance.", needs: "flex" },
  { q: "How is delivery confirmed?", a: "The seller cannot mark an order delivered without the buyer's 6-digit delivery PIN (or a verified carrier event). Share the PIN only when the item is handed over.", needs: "checkout" },
  { q: "Can I arrange delivery with the seller myself?", a: "Yes. Sellers can offer 'arrange delivery with buyer'. You then agree delivery directly. Integrated courier partners (GIG, Fez, Shipbubble) are coming soon; private couriers are seller-arranged.",
    needs: "checkout", soon: "Yes, agree it in the chat. Never pay for an item before you've received and checked it. Integrated courier partners (GIG, Fez, Shipbubble) are coming soon." },
  { q: "Am I protected if I pay a seller on WhatsApp or outside the app?", a: "No. Only payments made through Goods.ng Protected Checkout are covered by escrow protection and our dispute process. Outside transactions are between you and the seller.",
    needs: "checkout", soon: "No. Goods.ng doesn't handle payments yet, so any payment is between you and the seller. Protected Checkout, coming soon, will add escrow protection and a dispute process." },
  { q: "Can I negotiate the price?", a: "Yes, on listings marked negotiable. Make an offer and the seller can accept, decline or counter.",
    needs: "checkout", soon: "Yes, on listings marked negotiable: agree a price with the seller in the chat." },
  { q: "What does the Premium badge mean?", a: "The seller has a paid Premium subscription. It is different from the Verified badge, which means Goods.ng has checked their identity or business." },
  { q: "How do I become a verified seller?", a: "Verify your email and phone, then submit your ID (or CAC documents for businesses) from your seller dashboard." },
  { q: "How do refunds work?", a: "Approved refunds go back to your original payment method through our payment partner. See the Refund & Dispute Policy for details.", needs: "checkout" },
];

export default async function Page() {
  const off = await getComingSoon();
  const faq = FAQ.flatMap(({ q, a, needs, soon }): [string, string][] =>
    needs && off.has(needs) ? (soon ? [[q, soon]] : []) : a ? [[q, a]] : []);
  return (
    <ProsePage title="Frequently asked questions">
      <div className="not-prose divide-y divide-line">
        {faq.map(([q, a]) => (
          <details key={q} className="group py-3">
            <summary className="cursor-pointer list-none font-semibold marker:hidden">
              <span className="flex items-center justify-between gap-4">{q}<span className="text-brand-700 transition group-open:rotate-45">+</span></span>
            </summary>
            <p className="mt-2 text-ink/80">{a}</p>
          </details>
        ))}
      </div>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify({
        "@context": "https://schema.org", "@type": "FAQPage",
        mainEntity: faq.map(([q, a]) => ({ "@type": "Question", name: q, acceptedAnswer: { "@type": "Answer", text: a } })),
      }).replace(/</g, "\\u003c") }} />
    </ProsePage>
  );
}
