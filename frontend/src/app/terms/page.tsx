import type { Metadata } from "next";
import { ProsePage } from "@/components/prose";
import { ogImageUrl, pageMetadata } from "@/lib/seo";

export const metadata: Metadata = pageMetadata({
  title: "Terms & Conditions",
  description:
    "The rules for using the Goods.ng marketplace, including seller verification, fraud and impersonation, cooperation with law enforcement, payments, Goods Flex, payouts and disputes.",
  path: "/terms",
  image: ogImageUrl({
    eyebrow: "Legal",
    title: "Terms & Conditions",
    subtitle: "The rules for using the Goods.ng marketplace.",
    badge: "Legal",
  }),
  keywords: ["Goods.ng terms", "marketplace terms Nigeria", "user agreement", "seller terms"],
});

export default function Page() {
  return (
    <ProsePage title="Terms & Conditions" updated="7 December 2026">
      <h2>1. About these terms</h2>
      <p>These terms govern your use of Goods.ng (the &quot;Platform&quot;). By creating an account or using the Platform you agree to them. Goods.ng provides a marketplace that connects buyers and sellers; unless stated otherwise, Goods.ng is not the seller of items listed.</p>

      <h2>2. Our purpose: protecting buyers and honest sellers</h2>
      <p>Goods.ng is built to protect both buyers and sellers. To do that we make it deliberately hard for scammers and impersonators to list, sell or get paid on the Platform. Identity checks, listing reviews, payment protection and the other safeguards in these terms exist for that reason, and by using Goods.ng you agree to them.</p>

      <h2>3. Accounts</h2>
      <ul>
        <li>You must be at least 18 years old and provide accurate, current information, including your real full name.</li>
        <li>Each person may hold only one account, and one seller profile. You may not create accounts for someone else, buy, sell, rent or share an account, or open a new account after being suspended.</li>
        <li>You are responsible for keeping your login details secure and for activity on your account. Tell us immediately at support@goods.ng if you think someone else has accessed it.</li>
        <li>We may require a verified email address and phone number before you can check out, message, sell or use Goods Flex.</li>
      </ul>

      <h2>4. Seller verification</h2>
      <p>You can sell as an <strong>individual</strong> (selling your own items) or as a <strong>business</strong> (a company or business name registered with the Corporate Affairs Commission).</p>
      <ul>
        <li><strong>Phone:</strong> every seller must verify their phone number before listing anything.</li>
        <li><strong>Personal ID:</strong> every seller, including the owner of a business, must verify their identity with a valid government-issued ID (NIN, international passport, driver&apos;s licence or voter&apos;s card). You may list items before your ID is approved, but until it is: buyers will see your store and listings marked <strong>&quot;Not verified&quot;</strong>; your phone number and WhatsApp are never shown to buyers, who can contact you only through in-app chat; and you cannot withdraw money from your seller wallet.</li>
        <li><strong>Business:</strong> a business seller verifies the owner first, then the business with its CAC registration. Business verification is never granted before the owner&apos;s personal ID is approved. A business-verified store name must match its registration.</li>
        <li>Each ID may back only one seller account. An ID already linked to another seller, or to a seller removed for fraud, will be refused.</li>
        <li>When you submit a document you confirm that it is genuine, that it belongs to you (or, for CAC, to a business you are authorised to represent) and that the details match your account. You also agree that we may check it with official databases and verification partners, keep it for fraud-prevention purposes, and share it with law enforcement as described in section 7.</li>
        <li>Verification badges show that our checks were passed at the time; they are not a guarantee of a seller&apos;s future conduct. We may ask you to verify again, and may withdraw a badge, at any time.</li>
      </ul>

      <h2>5. Listings and delivery</h2>
      <p>Sellers must own or be authorised to sell listed items, describe them accurately and comply with Nigerian law. Prohibited items include counterfeit goods, weapons, drugs, stolen property and anything illegal to sell in Nigeria. You may only list items you physically have or can lawfully supply, at the price and in the condition shown, using your own photos or photos you have the right to use. We may review, hold, remove or refuse any listing at our discretion. A listing reported by several different users may be taken down automatically while we review it.</p>
      <p>Delivery may be by pickup, seller-arranged delivery, a private courier, or arranged directly between buyer and seller outside the Platform. Integrated courier partners are not live yet. Where a seller marks an order delivered, the buyer receives a delivery PIN and must share it at handover; the seller cannot mark delivery without it.</p>

      <h2>6. Ways to transact</h2>
      <p><strong>Protected Checkout:</strong> payments are processed and held by our licensed payment and escrow partner and released in line with our Refund &amp; Dispute Policy. <strong>Direct contact or outside payment:</strong> if you choose to arrange delivery or pay the seller outside the Platform, that transaction is solely between buyer and seller and is not covered by escrow protection or dispute resolution. You will always see this warning and must confirm it before proceeding.</p>

      <h2>7. Fraud, impersonation and law enforcement</h2>
      <p>The following are strictly prohibited:</p>
      <ul>
        <li>Pretending to be another person, seller or business, or to be Goods.ng, its staff, support team or a payment partner — including through your name, store name, logo, photos or messages.</li>
        <li>Using a forged, altered, stolen or borrowed ID or CAC document, or someone else&apos;s phone number, bank account or identity.</li>
        <li>Listing items you do not have or do not intend to deliver, taking payment and failing to deliver, bait-and-switch, counterfeit goods, or fake reviews, ratings or reports.</li>
        <li>Asking a buyer to pay outside the Platform while claiming the payment is protected, sending fake payment alerts or receipts, or asking for passwords, one-time codes, delivery PINs or card details.</li>
        <li>Creating new accounts to get around limits, reviews or a suspension.</li>
      </ul>
      <p>If we reasonably suspect fraud, impersonation or any of the conduct above, we may, without prior notice: remove or hold listings; suspend or close accounts; freeze payouts and withhold funds in your seller wallet while we investigate, and use them to refund affected buyers where permitted by law; block your ID, phone number and bank account from being used on Goods.ng again; and report the matter to the authorities.</p>
      <p><strong>Cooperation with law enforcement.</strong> Where we reasonably believe it is necessary to investigate, prevent or prosecute fraud or other crime, to protect a victim, or where we receive a lawful request or court order, we may share your personal information and verification documents — including your name, contact details, ID and CAC documents, photos, bank and payout details, listings, messages, order, payment and delivery records, and device and log data — with the Nigeria Police Force, the Economic and Financial Crimes Commission (EFCC), other competent law enforcement and regulatory authorities, courts, and the payment partners and banks involved, as permitted by the Nigeria Data Protection Act 2023. We may also share relevant information with the other party to a transaction so they can report a crime. We keep the records needed to support an investigation even after an account is closed.</p>
      <p>Victims of fraud should report it to us immediately through the Platform or at support@goods.ng. You can also report any listing, seller or message from the Platform.</p>

      <h2>8. Fees and payments</h2>
      <ul>
        <li>Listing is free.</li>
        <li>Sellers pay a commission on completed Protected Checkout sales; buyers pay a protection fee shown at checkout.</li>
        <li>Premium Seller subscriptions and promotions are billed as displayed.</li>
        <li>Goods Flex adds a financing charge of <strong>3% per month on the financed balance</strong>, shown with the total payable before acceptance.</li>
        <li>Fees may change with notice. Existing orders keep the fees shown when they were created.</li>
      </ul>

      <h2>9. Premium Seller</h2>
      <p>Premium status is a paid subscription giving additional features. It is separate from identity or business verification, does not replace it, and is not an endorsement of a seller.</p>
      <p>Premium listings may be given higher placement on Goods.ng, shown in promoted (&quot;Top&quot;) positions, and advertised by Goods.ng on other platforms such as Google and Facebook/Instagram, using the listing&apos;s title, photos, price and description. Goods.ng decides where and how its own advertising runs and pays for it; this doesn&apos;t guarantee any number of views, enquiries or sales.</p>

      <h2>10. Goods Flex — buyer terms</h2>
      <p>Goods Flex lets an approved buyer pay <strong>40% of the item price today</strong> and spread the remaining <strong>60% over 3 or 6 months</strong>. A financing charge of <strong>3% per month on the financed balance</strong> applies. The exact down payment, charge, total payable and instalment schedule are shown before you accept, and the final credit decision is made by our licensed lending partner.</p>
      <p>Goods.ng does not lend money or make the credit decision. Your limit is calculated from the bank transactions you choose to share and the verification steps you complete; it is not a promise that any particular purchase will be approved. You may have only one Goods Flex plan running at a time, and a new plan is only available after the previous plan is fully paid or cancelled. Late or missed instalments may lead to collection action through the lending partner and may affect future eligibility.</p>

      <h2>11. Goods Flex — seller terms</h2>
      <p>Goods Flex is <strong>opt-in on each listing</strong>. By enabling it, the seller agrees to wait for the financed portion: after delivery the seller receives the down-payment share, and the remaining 60% is paid in monthly instalments as the buyer pays. This can take the full 3 or 6 months.</p>
      <p>The seller receives <strong>70% of the 3% monthly financing charge</strong>; Goods.ng keeps 30% for verification, collections, support and protection. Standard commission and protection fees still apply. If the buyer misses payments, the unpaid instalments are not released to the seller; Goods.ng will pursue collection but does not guarantee the unpaid balance. Sellers can turn Goods Flex off for future listings; accepted plans continue. Full seller terms are at <a href="/seller/flex-terms">/seller/flex-terms</a>.</p>

      <h2>12. Guarantors</h2>
      <p>A guarantor is required before you can use Goods Flex. By naming a guarantor, you confirm you have their permission to share their name and phone number with us. Your guarantor will receive a link explaining the request and the maximum amount they may be asked to cover, and must consent before your limit is activated. A guarantor may decline or withdraw consent, in which case your Goods Flex limit is suspended until another guarantor consents. Guarantor obligations are governed by the lending partner&apos;s agreement and applicable law.</p>

      <h2>13. Seller wallet and payouts</h2>
      <p>Released earnings are held in your seller wallet. Withdrawals are only available once your personal ID has been approved, and only to a bank account in your own name (or, for a verified business, in the business&apos;s registered name). Funds clear for <strong>24 hours</strong> after release so a buyer can raise a post-delivery complaint. Withdrawals are reviewed by an authorised administrator and are then sent to your verified bank account by our licensed payout partner; <strong>allow at least 24 hours after a withdrawal is initiated</strong> for the money to arrive. Failed transfers return the funds to your available balance. A buyer complaint, a dispute or a fraud investigation may place the affected amount, and in some cases all your payouts, on hold until resolved.</p>

      <h2>14. Liability</h2>
      <p>To the extent permitted by law, Goods.ng is not liable for transactions completed outside Protected Checkout or for the quality, safety or legality of items listed by sellers.</p>

      <h2>15. Governing law</h2>
      <p>These terms are governed by the laws of the Federal Republic of Nigeria.</p>
    </ProsePage>
  );
}
