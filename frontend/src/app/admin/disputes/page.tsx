"use client";

import { Gavel } from "lucide-react";
import { AdminPageHeader, FilterChips, StatusBadge, askValue } from "@/components/admin-ui";
import Link from "next/link";
import { useState } from "react";
import { AdminTable, askReason } from "@/components/admin-table";
import { Button, useToast } from "@/components/ui";
import { http, errorMessage } from "@/lib/api";
import { date, naira, titleCase } from "@/lib/format";

type D = { id: string; order_id: string; order_number: string; status: string; reason: string; opened_by: string; description: string; amount: string; seller_amount: string; payment_method: string; created_at: string };

export default function Page() {
  const toast = useToast();
  const [status, setStatus] = useState("");
  const resolve = async (d: D, outcome: string, reload: () => void) => {
    let refund_amount: string | undefined;
    if (outcome === "partial_refund") {
      const v = await askValue("Amount to refund the buyer (₦)", { label: "Amount", type: "number", min: 1 }, {
        message: <>Comes out of the seller&apos;s share of {naira(d.seller_amount)}; the seller gets the rest. Must be less than that. Our fees are unchanged.</>,
        confirmLabel: "Next",
      });
      if (!v) return;
      if (!(Number(v) > 0 && Number(v) < Number(d.seller_amount))) { toast(`Enter an amount below ${naira(d.seller_amount)}. For everything, use Refund buyer.`, "bad"); return; }
      refund_amount = Number(v).toFixed(2);
    }
    const needsApproval = outcome === "refund_buyer" || outcome === "partial_refund";
    const notes = await askReason(needsApproval ? "Resolution notes (refund needs a second admin's approval):" : "Resolution notes:", 10); if (!notes) return;
    try { await http.post(`/admin/disputes/${d.id}/resolve`, { outcome, notes, refund_amount }); toast(needsApproval ? "Sent for a second admin's approval" : "Dispute resolved"); reload(); } catch (e) { toast(errorMessage(e), "bad"); }
  };
  return (
    <><AdminPageHeader icon={Gavel} title="Disputes" description="Review evidence and decide: release to the seller, refund the buyer in full or in part, or close." />
    <AdminTable<D> path="/admin/disputes" query={{ status: status || undefined }} filters={<FilterChips label="Status" value={status} onChange={setStatus} options={[{ value: "", label: "Open & under review" }, ...["resolved_buyer", "resolved_split", "resolved_seller", "cancelled"].map((s) => ({ value: s, label: titleCase(s) }))]} />} columns={[
      { key: "o", label: "Order", render: (d) => <><Link href={`/orders/${d.order_id}`} className="font-mono text-brand-700">{d.order_number}</Link><p className="text-xs text-muted">{naira(d.amount)}</p></> },
      { key: "r", label: "Reason", render: (d) => <><p className="font-medium">{titleCase(d.reason)}</p><p className="text-xs text-muted">Opened by {d.opened_by}</p></> },
      { key: "d", label: "Description", render: (d) => <p className="max-w-sm text-xs">{d.description}</p> },
      { key: "s", label: "Status", render: (d) => <StatusBadge status={d.status} /> },
      { key: "t", label: "Opened", render: (d) => date(d.created_at) },
    ]} actions={(d, reload) => ["open", "under_review"].includes(d.status) ? (<div className="flex flex-col gap-1">
      {d.status === "open" && <Button size="sm" variant="ghost" onClick={async () => { await http.post(`/admin/disputes/${d.id}/review`).catch(() => {}); reload(); }}>Start review</Button>}
      <Button size="sm" onClick={() => resolve(d, "release_to_seller", reload)}>Release to seller</Button>
      {d.payment_method !== "bnpl" && <Button size="sm" variant="outline" onClick={() => resolve(d, "partial_refund", reload)}>Partial refund</Button>}
      <Button size="sm" variant="danger" onClick={() => resolve(d, "refund_buyer", reload)}>Refund buyer</Button>
      <Button size="sm" variant="outline" onClick={() => resolve(d, "cancel", reload)}>Close, no action</Button>
    </div>) : null} /></>
  );
}
