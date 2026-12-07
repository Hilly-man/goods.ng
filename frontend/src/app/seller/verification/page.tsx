"use client";

import Link from "next/link";
import { useState } from "react";
import clsx from "clsx";
import { Briefcase, CheckCircle2, Clock, Lock } from "lucide-react";
import { useAuth } from "@/components/auth-provider";
import { RequireAuth } from "@/components/require-auth";
import { Alert, Badge, Button, Input, PageLoader, Select, useToast } from "@/components/ui";
import { http, errorMessage } from "@/lib/api";
import { useApi } from "@/lib/hooks";
import { date, titleCase, VERIFICATION_LABEL } from "@/lib/format";
import type { User, VerificationLevel } from "@/lib/types";

type Req = { id: string; level_requested: string; document_type: string; document_number: string; status: string; review_notes: string | null; created_at: string };
type V = { current_level: VerificationLevel; requests: Req[] };
type Level = "identity_verified" | "business_verified";

const PERSONAL_DOCS = [["nin", "NIN slip / card"], ["intl_passport", "International passport"], ["drivers_licence", "Driver's licence"], ["voters_card", "Voter's card"]];

/** One verification step's submission form. Personal uses a personal ID; business uses the CAC certificate. */
function StepForm({ level, onDone }: { level: Level; onDone: () => void }) {
  const toast = useToast();
  const business = level === "business_verified";
  const [doc, setDoc] = useState("nin");
  const [num, setNum] = useState("");
  const [biz, setBiz] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [consent, setConsent] = useState(false);
  const [busy, setBusy] = useState(false);
  return (
    <form className="mt-3 space-y-3" onSubmit={async (e) => {
      e.preventDefault();
      if (!file) return toast("Attach a clear photo of the document", "bad");
      if (!consent) return toast("Tick the confirmation box to continue", "bad");
      setBusy(true);
      const fd = new FormData();
      fd.append("level", level); fd.append("document_type", business ? "cac" : doc); fd.append("document_number", num);
      if (business && biz) fd.append("business_name", biz);
      fd.append("consent", "true");
      fd.append("file", file);
      try { await http.post("/sellers/me/verification", fd); toast("Submitted for review"); onDone(); }
      catch (err) { toast(errorMessage(err), "bad"); } finally { setBusy(false); }
    }}>
      {!business && <Select label="Document" value={doc} onChange={(e) => setDoc(e.target.value)}>{PERSONAL_DOCS.map(([v, l]) => <option key={v} value={v}>{l}</option>)}</Select>}
      {business && <Input label="Registered business name" required value={biz} onChange={(e) => setBiz(e.target.value)} />}
      <Input label={business ? "RC / BN number" : "Document number"} required value={num} onChange={(e) => setNum(e.target.value)} hint="Encrypted and only visible to authorised verification staff." />
      <label className="block">
        <span className="label">{business ? "Photo of your CAC certificate" : "Photo of your ID"}</span>
        <input type="file" accept="image/jpeg,image/png,image/webp" required onChange={(e) => setFile(e.target.files?.[0] ?? null)} className="text-sm" />
      </label>
      <label className="flex items-start gap-2.5 rounded-lg border border-line bg-canvas p-3 text-sm">
        <input type="checkbox" className="mt-0.5 size-4 shrink-0 accent-brand-700" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
        <span>
          {business
            ? "I confirm this registration belongs to a business I own or am authorised to represent, and the details are true."
            : "I confirm this is my own ID and the details match my Goods.ng account."}{" "}
          I understand Goods.ng checks documents to keep scammers off the platform, and may share them with law enforcement
          (such as the Police or EFCC) if fraud is suspected. See our <Link href="/terms" className="underline">Terms</Link> and{" "}
          <Link href="/privacy" className="underline">Privacy Policy</Link>.
        </span>
      </label>
      <Button type="submit" loading={busy} disabled={!consent}>Submit for review</Button>
    </form>
  );
}

function Step({ n, title, blurb, state, children }: {
  n: number; title: string; blurb: string; state: "done" | "review" | "open" | "locked"; children?: React.ReactNode;
}) {
  const icon = { done: <CheckCircle2 className="size-5 text-brand-700" />, review: <Clock className="size-5 text-amber-600" />,
    open: <span className="grid size-5 place-items-center rounded-full bg-brand-700 text-[11px] font-bold text-white">{n}</span>,
    locked: <Lock className="size-4 text-muted" /> }[state];
  const badge = { done: <Badge tone="good">Verified</Badge>, review: <Badge tone="warn">Under review</Badge>, open: null,
    locked: <Badge tone="neutral">Locked</Badge> }[state];
  return (
    <section className={clsx("card p-5", state === "locked" && "opacity-70")}>
      <div className="flex items-start gap-3">
        <span className="mt-0.5 grid size-6 shrink-0 place-items-center">{icon}</span>
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h2 className="font-semibold">Step {n} · {title}</h2>
            {badge}
          </div>
          <p className="mt-0.5 text-sm text-muted">{blurb}</p>
          {children}
        </div>
      </div>
    </section>
  );
}

/** Individuals who later register a business can switch; businesses do personal, then business verification. */
function SwitchToBusiness({ onDone }: { onDone: () => void }) {
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  return (
    <div className="card flex flex-col gap-3 p-4 sm:flex-row sm:items-center">
      <div className="flex flex-1 gap-3">
        <Briefcase className="mt-0.5 size-5 shrink-0 text-brand-700" />
        <p className="text-sm"><b>Registered a business?</b> Switch to a business seller account to add CAC business verification after your personal verification.</p>
      </div>
      <Button size="sm" variant="outline" className="self-start sm:self-auto" loading={busy} onClick={async () => {
        setBusy(true);
        try { await http.patch("/sellers/me", { seller_type: "business" }); toast("You're now selling as a business"); onDone(); }
        catch (e) { toast(errorMessage(e), "bad"); } finally { setBusy(false); }
      }}>Switch to business</Button>
    </div>
  );
}

function View({ user }: { user: User }) {
  const { reload: reloadUser } = useAuth();
  const { data, reload } = useApi<V>("/sellers/me/verification");
  if (!data) return <PageLoader />;
  const isBusiness = user.seller?.seller_type === "business";
  const lvl = data.current_level;
  const personalDone = lvl === "identity_verified" || lvl === "business_verified";
  const businessDone = lvl === "business_verified";
  const pendingFor = (l: Level) => data.requests.some((r) => r.status === "pending" && r.level_requested === l);
  const anyPending = data.requests.some((r) => r.status === "pending");

  const personal = personalDone ? "done" : pendingFor("identity_verified") ? "review" : "open";
  const business = businessDone ? "done" : pendingFor("business_verified") ? "review" : personalDone ? "open" : "locked";

  return (
    <div className="space-y-4">
      <div className="card p-5"><p className="text-sm text-muted">Current level</p><p className="text-xl font-bold">{VERIFICATION_LABEL[lvl]}</p></div>
      {!user.phone_verified && (
        <Alert tone="warn" title="Verify your phone first">Phone verification is required before submitting documents. <Link href="/account" className="underline">Verify now</Link></Alert>
      )}
      <p className="text-sm text-muted">
        {isBusiness
          ? "Business sellers verify in two steps: first yourself as the owner, then your business."
          : "You're selling as an individual: verifying your ID is all you need for the Verified badge and every verified-seller benefit."}
      </p>
      {!personalDone && (
        <Alert tone="info" title="Why we ask for ID">
          Goods.ng protects buyers and honest sellers by keeping scammers out. You can list now, but until your ID is approved buyers see your store as
          <b> Not verified</b>, your phone and WhatsApp stay hidden (buyers can only chat with you in the app), and you can&apos;t withdraw earnings.
          Verifying earns the Verified badge and removes these limits.
        </Alert>
      )}

      <Step n={1} title="Personal verification" state={personal}
        blurb="Confirm who you are with a government ID. Earns the “ID verified” badge.">
        {personal === "review" && <p className="mt-2 text-sm">We&apos;re reviewing your ID. This usually takes 1–2 working days.</p>}
        {personal === "open" && user.phone_verified && !anyPending && <StepForm level="identity_verified" onDone={reload} />}
      </Step>

      {!isBusiness && <SwitchToBusiness onDone={() => { reloadUser(); reload(); }} />}

      {isBusiness && <Step n={2} title="Business verification (CAC)" state={business}
        blurb="Confirm your registered business with its CAC certificate. Earns the “Business verified” badge.">
        {business === "locked" && <p className="mt-2 text-sm">Complete personal verification first — business verification unlocks once your ID is approved.</p>}
        {business === "review" && <p className="mt-2 text-sm">We&apos;re reviewing your CAC documents. This usually takes 1–2 working days.</p>}
        {business === "open" && user.phone_verified && !anyPending && <StepForm level="business_verified" onDone={reload} />}
      </Step>}

      {data.requests.length > 0 && (
        <ul className="card divide-y divide-line">
          {data.requests.map((r) => (
            <li key={r.id} className="flex items-center justify-between p-3 text-sm">
              <span>{r.level_requested === "business_verified" ? "Business" : "Personal"} · {titleCase(r.document_type)} {r.document_number}<span className="block text-xs text-muted">{date(r.created_at)}{r.review_notes && ` · ${r.review_notes}`}</span></span>
              <Badge tone={r.status === "approved" ? "good" : r.status === "rejected" ? "bad" : "warn"} className="capitalize">{r.status}</Badge>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

export default function Page() {
  return <RequireAuth seller>{(u) => <><h1 className="mb-4 text-2xl font-bold">Verification</h1><View user={u} /></>}</RequireAuth>;
}
