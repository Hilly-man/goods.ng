"use client";

import { Store } from "lucide-react";
import { AdminPageHeader, askValue } from "@/components/admin-ui";
import Link from "next/link";
import { useState } from "react";
import { AdminTable, askReason } from "@/components/admin-table";
import { useAdminBase } from "@/lib/admin-area";
import { useApi } from "@/lib/hooks";
import { naira } from "@/lib/format";
import { Badge, Button, useToast } from "@/components/ui";
import { http, errorMessage } from "@/lib/api";
import { titleCase } from "@/lib/format";

type S = { id: string; store_name: string; slug: string; verification_level: string; is_suspended: boolean; suspended_for_fraud?: boolean; rating_avg: string; rating_count: number; completed_sales: number; owner_email: string; created_at: string; wallet_available?: string; wallet_on_hold?: string };

export default function Page() {
  const toast = useToast();
  const base = useAdminBase();
  const { data: me } = useApi<{ permissions: string[] }>("/admin/me");
  const canSeeMoney = Boolean(me?.permissions?.includes("payments.view"));
  const [plan, setPlan] = useState("premium_monthly");
  return (
    <><AdminPageHeader icon={Store} title="Sellers" description="Search stores, grant Premium or suspend sellers." />
    <AdminTable<S> path="/admin/sellers" searchable filters={<select className="input w-auto" value={plan} onChange={(e) => setPlan(e.target.value)} aria-label="Plan for grants"><option value="premium_monthly">Grant: Premium Monthly</option><option value="premium_quarterly">Grant: Premium Quarterly</option><option value="business_annual">Grant: Business Annual</option></select>} columns={[
      { key: "n", label: "Store", render: (s) => <><Link href={`${base}/sellers/${s.id}`} className="font-medium text-brand-700">{s.store_name}</Link><p className="text-xs text-muted">{s.owner_email}</p></> },
      { key: "v", label: "Verification", render: (s) => titleCase(s.verification_level) },
      { key: "r", label: "Rating", render: (s) => `${Number(s.rating_avg).toFixed(1)} (${s.rating_count})` },
      { key: "c", label: "Sales", render: (s) => s.completed_sales },
      { key: "st", label: "Status", render: (s) => <Badge tone={s.is_suspended ? "bad" : "good"}>{s.suspended_for_fraud ? "Suspended · fraud" : s.is_suspended ? "Suspended" : "Active"}</Badge> },
      ...(canSeeMoney ? [{ key: "w", label: "Wallet", render: (s: S) => <><b>{naira(s.wallet_available ?? "0")}</b>{Number(s.wallet_on_hold ?? 0) > 0 && <p className="text-xs text-amber-700">{naira(s.wallet_on_hold ?? "0")} on hold</p>}</> }] : []),
    ]} actions={(s, reload) => (<>
      <Button size="sm" variant="outline" onClick={async () => {
        const reason = await askReason("Reason for granting premium (e.g. promotion, compensation):", 5); if (!reason) return;
        const days = Number(await askValue("How many days of Premium?", { label: "Days", type: "number", initial: "30" }, { confirmLabel: "Grant Premium" })); if (!days) return;
        try { await http.post("/admin/subscriptions/grant", { seller_id: s.id, plan_code: plan, days, reason }); toast("Premium granted"); } catch (e) { toast(errorMessage(e), "bad"); }
      }}>Grant premium</Button>
      <Button size="sm" variant={s.is_suspended ? "secondary" : "danger"} onClick={async () => {
        const reason = await askReason(s.is_suspended ? `Reinstate ${s.store_name}?` : `Suspend ${s.store_name}?`, 3, { message: s.is_suspended ? "Their listings become visible again." : "Their listings are hidden and they can’t sell until reinstated.", confirmLabel: s.is_suspended ? "Reinstate" : "Suspend seller", tone: s.is_suspended ? "default" : "danger" }); if (!reason) return;
        try { await http.post(`/admin/sellers/${s.id}/suspend`, { suspended: !s.is_suspended, reason }); reload(); } catch (e) { toast(errorMessage(e), "bad"); }
      }}>{s.is_suspended ? "Reinstate" : "Suspend"}</Button>
      {!s.is_suspended && <Button size="sm" variant="danger" onClick={async () => {
        const reason = await askReason(`Suspend ${s.store_name} for fraud?`, 3, { message: "Hides their listings, freezes their payouts and blocks their ID from opening another seller account. Record what happened — this may be shared with law enforcement.", confirmLabel: "Suspend for fraud", tone: "danger" }); if (!reason) return;
        try { await http.post(`/admin/sellers/${s.id}/suspend`, { suspended: true, fraud: true, reason }); toast("Suspended for fraud; payouts frozen"); reload(); } catch (e) { toast(errorMessage(e), "bad"); }
      }}>Fraud</Button>}
    </>)} /></>
  );
}
