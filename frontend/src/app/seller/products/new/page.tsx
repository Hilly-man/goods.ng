"use client";

import Link from "next/link";
import { RequireAuth } from "@/components/require-auth";
import { ProductForm } from "@/components/product-form";
import { Alert } from "@/components/ui";

const ID_VERIFIED = ["identity_verified", "business_verified"];

export default function Page() {
  return (
    <RequireAuth seller>
      {(user) => (
        <>
          <h1 className="mb-4 text-2xl font-bold">Post a new listing</h1>
          {!user.phone_verified ? (
            <Alert tone="warn" title="Verify your phone to start listing" className="mb-4">
              Every seller verifies their phone number before listing. <Link href="/account" className="underline">Verify now</Link>
            </Alert>
          ) : !ID_VERIFIED.includes(user.seller?.verification_level ?? "") ? (
            <Alert tone="info" title="Buyers will see you as “Not verified”" className="mb-4">
              To protect buyers, sellers who haven&apos;t verified their ID are labelled <b>Not verified</b> and their phone and WhatsApp are hidden — buyers can
              only chat with you in the app.{" "}
              <Link href="/seller/verification" className="underline">Verify your ID</Link> to earn the Verified badge, show your contact details and withdraw earnings.
            </Alert>
          ) : null}
          <ProductForm />
        </>
      )}
    </RequireAuth>
  );
}
