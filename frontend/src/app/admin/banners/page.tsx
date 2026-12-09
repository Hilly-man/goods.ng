"use client";

import { useRef, useState } from "react";
import { ArrowDown, ArrowUp, GalleryHorizontal, ImagePlus, Plus, Trash2 } from "lucide-react";
import { AdminPageHeader, confirmAction } from "@/components/admin-ui";
import { Badge, Button, Checkbox, Input, Modal, PageLoader, Select, Textarea, useToast } from "@/components/ui";
import { PromoBanner } from "@/components/promo-banner";
import { http, errorMessage } from "@/lib/api";
import { date } from "@/lib/format";
import { useApi } from "@/lib/hooks";
import type { HomeBanner } from "@/lib/types";

type Draft = {
  eyebrow: string; title: string; body: string; cta_label: string; link_url: string;
  theme: HomeBanner["theme"]; is_active: boolean; starts_at: string; ends_at: string;
};

const EMPTY: Draft = { eyebrow: "", title: "", body: "", cta_label: "Shop now", link_url: "/", theme: "forest", is_active: true, starts_at: "", ends_at: "" };

/** ISO -> value for <input type="datetime-local"> in the admin's own timezone. */
function toLocal(iso: string | null) {
  if (!iso) return "";
  const d = new Date(iso);
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

function draftOf(b: HomeBanner): Draft {
  return { eyebrow: b.eyebrow ?? "", title: b.title, body: b.body ?? "", cta_label: b.cta_label ?? "", link_url: b.link_url,
    theme: b.theme, is_active: b.is_active, starts_at: toLocal(b.starts_at), ends_at: toLocal(b.ends_at) };
}

function payload(d: Draft) {
  return { eyebrow: d.eyebrow || null, title: d.title, body: d.body || null, cta_label: d.cta_label || null, link_url: d.link_url,
    theme: d.theme, is_active: d.is_active,
    starts_at: d.starts_at ? new Date(d.starts_at).toISOString() : null,
    ends_at: d.ends_at ? new Date(d.ends_at).toISOString() : null };
}

function status(b: HomeBanner): { label: string; tone: "good" | "warn" | "neutral" } {
  const now = Date.now();
  if (!b.is_active) return { label: "Off", tone: "neutral" };
  if (b.starts_at && new Date(b.starts_at).getTime() > now) return { label: `Starts ${date(b.starts_at)}`, tone: "warn" };
  if (b.ends_at && new Date(b.ends_at).getTime() <= now) return { label: "Ended", tone: "neutral" };
  return { label: b.ends_at ? `Live until ${date(b.ends_at)}` : "Live", tone: "good" };
}

export default function Page() {
  const { data, reload } = useApi<HomeBanner[]>("/admin/banners");
  const toast = useToast();
  const [editing, setEditing] = useState<HomeBanner | "new" | null>(null);
  const [draft, setDraft] = useState<Draft>(EMPTY);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const fileInput = useRef<HTMLInputElement>(null);
  const [uploadFor, setUploadFor] = useState<string | null>(null);

  if (!data) return <PageLoader />;

  const openEditor = (b: HomeBanner | "new") => {
    setEditing(b);
    setDraft(b === "new" ? EMPTY : draftOf(b));
    setError(null);
  };
  const set = <K extends keyof Draft>(k: K, v: Draft[K]) => setDraft((d) => ({ ...d, [k]: v }));

  async function save(e: React.FormEvent) {
    e.preventDefault();
    if (!editing) return;
    setBusy(true);
    setError(null);
    try {
      if (editing === "new") await http.post("/admin/banners", payload(draft));
      else await http.patch(`/admin/banners/${editing.id}`, payload(draft));
      toast(editing === "new" ? "Banner added" : "Banner saved");
      setEditing(null);
      reload();
    } catch (err) { setError(errorMessage(err)); } finally { setBusy(false); }
  }

  async function toggle(b: HomeBanner) {
    try { await http.patch(`/admin/banners/${b.id}`, payload({ ...draftOf(b), is_active: !b.is_active })); reload(); }
    catch (err) { toast(errorMessage(err), "bad"); }
  }

  async function move(i: number, d: number) {
    const ids = data!.map((b) => b.id);
    const j = i + d;
    if (j < 0 || j >= ids.length) return;
    [ids[i], ids[j]] = [ids[j], ids[i]];
    try { await http.post("/admin/banners/reorder", { ids }); reload(); } catch (err) { toast(errorMessage(err), "bad"); }
  }

  async function remove(b: HomeBanner) {
    if (!(await confirmAction({ title: "Delete this banner?", message: `“${b.title}” will be removed from the home page.`, confirmLabel: "Delete", tone: "danger" }))) return;
    try { await http.del(`/admin/banners/${b.id}`); toast("Banner deleted"); reload(); } catch (err) { toast(errorMessage(err), "bad"); }
  }

  async function upload(files: FileList | null) {
    const id = uploadFor;
    if (!files?.length || !id) return;
    setBusy(true);
    try {
      const fd = new FormData();
      fd.append("file", files[0]);
      await http.post(`/admin/banners/${id}/image`, fd);
      toast("Photo added");
      reload();
    } catch (err) { toast(errorMessage(err), "bad"); }
    finally { setBusy(false); setUploadFor(null); if (fileInput.current) fileInput.current.value = ""; }
  }

  async function removeImage(b: HomeBanner) {
    try { await http.del(`/admin/banners/${b.id}/image`); toast("Photo removed"); reload(); } catch (err) { toast(errorMessage(err), "bad"); }
  }

  const preview: HomeBanner = {
    id: "preview", sort_order: 0, image_url: editing && editing !== "new" ? editing.image_url : null,
    eyebrow: draft.eyebrow || null, title: draft.title || "Your headline", body: draft.body || null,
    cta_label: draft.cta_label || null, link_url: draft.link_url || "/", theme: draft.theme, is_active: draft.is_active,
    starts_at: null, ends_at: null,
  };

  return (
    <div className="space-y-4">
      <AdminPageHeader icon={GalleryHorizontal} title="Home banners"
        description="The sliding promo banners under the categories on the home page, on the website and the app. Changes show within a minute."
        actions={<Button size="sm" onClick={() => openEditor("new")}><Plus className="size-4" />New banner</Button>} />

      <input ref={fileInput} type="file" accept="image/jpeg,image/png,image/webp" className="hidden" onChange={(e) => upload(e.target.files)} />

      {data.length === 0 && (
        <div className="card p-6 text-sm text-muted">No banners. The promo row is hidden on the home page until you add one.</div>
      )}

      <ul className="grid gap-4 md:grid-cols-2">
        {data.map((b, i) => {
          const s = status(b);
          return (
            <li key={b.id} className="card space-y-3 p-3">
              <div className={b.is_active ? "" : "opacity-60"}><PromoBanner banner={b} preview /></div>
              <div className="flex flex-wrap items-center gap-2 text-sm">
                <Badge tone={s.tone}>{s.label}</Badge>
                <span className="min-w-0 flex-1 truncate text-xs text-muted" title={b.link_url}>Links to {b.link_url}</span>
                <button aria-label="Move earlier" className="p-1 text-muted hover:text-ink disabled:opacity-30" disabled={i === 0} onClick={() => move(i, -1)}><ArrowUp className="size-4" /></button>
                <button aria-label="Move later" className="p-1 text-muted hover:text-ink disabled:opacity-30" disabled={i === data.length - 1} onClick={() => move(i, 1)}><ArrowDown className="size-4" /></button>
              </div>
              <div className="flex flex-wrap gap-2">
                <Button size="sm" variant="outline" onClick={() => openEditor(b)}>Edit</Button>
                <Button size="sm" variant="outline" onClick={() => toggle(b)}>{b.is_active ? "Turn off" : "Turn on"}</Button>
                <Button size="sm" variant="ghost" loading={busy && uploadFor === b.id} onClick={() => { setUploadFor(b.id); fileInput.current?.click(); }}>
                  <ImagePlus className="size-4" />{b.image_url ? "Change photo" : "Add photo"}
                </Button>
                {b.image_url && <Button size="sm" variant="ghost" onClick={() => removeImage(b)}>Remove photo</Button>}
                <Button size="sm" variant="ghost" className="ml-auto text-red-600" onClick={() => remove(b)}><Trash2 className="size-4" />Delete</Button>
              </div>
            </li>
          );
        })}
      </ul>

      <p className="text-xs text-muted">
        Tip: two banners show side by side on computers and one at a time on phones, sliding automatically. Photos look best
        wide (about 2:1, at least 1200 × 600) with the important part on the right, because the text sits on the left.
      </p>

      <Modal open={editing !== null} onClose={() => setEditing(null)} size="lg" title={editing === "new" ? "New banner" : "Edit banner"}
        footer={<>
          <Button variant="ghost" onClick={() => setEditing(null)}>Cancel</Button>
          <Button type="submit" form="banner-form" loading={busy}>{editing === "new" ? "Add banner" : "Save"}</Button>
        </>}>
        <form id="banner-form" onSubmit={save} className="space-y-3">
          <PromoBanner banner={preview} preview />
          {editing === "new" && <p className="text-xs text-muted">You can add a background photo after saving.</p>}
          <div className="grid gap-3 sm:grid-cols-2">
            <Input label="Small label (optional)" value={draft.eyebrow} maxLength={40} onChange={(e) => set("eyebrow", e.target.value)} placeholder="e.g. Detty December Sale" />
            <Select label="Colour" value={draft.theme} onChange={(e) => set("theme", e.target.value as Draft["theme"])}>
              <option value="forest">Forest green</option>
              <option value="lime">Lime</option>
              <option value="light">White</option>
            </Select>
          </div>
          <Input label="Headline" value={draft.title} required minLength={3} maxLength={120} onChange={(e) => set("title", e.target.value)} placeholder="e.g. Up to 30% off phones this week" />
          <Textarea label="Supporting text (optional)" value={draft.body} maxLength={300} onChange={(e) => set("body", e.target.value)} />
          <div className="grid gap-3 sm:grid-cols-2">
            <Input label="Button text (optional)" value={draft.cta_label} maxLength={40} onChange={(e) => set("cta_label", e.target.value)} placeholder="Shop now" />
            <Input label="Opens" value={draft.link_url} required maxLength={500} onChange={(e) => set("link_url", e.target.value)}
              hint="A page on Goods.ng, e.g. /search?q=phones or /c/phones, or a full https:// link" />
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <Input label="Start showing (optional)" type="datetime-local" value={draft.starts_at} onChange={(e) => set("starts_at", e.target.value)} />
            <Input label="Stop showing (optional)" type="datetime-local" value={draft.ends_at} onChange={(e) => set("ends_at", e.target.value)} />
          </div>
          <Checkbox label="Show on the home page" checked={draft.is_active} onChange={(e) => set("is_active", e.target.checked)} />
          {error && <p role="alert" className="text-sm text-red-600">{error}</p>}
        </form>
      </Modal>
    </div>
  );
}
