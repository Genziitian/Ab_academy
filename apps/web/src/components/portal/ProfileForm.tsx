"use client";

import { useActionState, useState } from "react";
import { btn, field, label } from "@/components/ui";
import { useLocale, useT } from "@/lib/i18n/client";
import type { Category } from "@/lib/portal/categories";
import { linkWhatsApp, saveStudentProfile, type LinkState, type ProfileState } from "@/app/(focus)/welcome/actions";

type Props = {
  mode: "welcome" | "edit";
  next?: string;
  categories: Category[];
  name: string;
  /** The account's own sign-in email (Google or email + password), shown read-only. */
  signInEmail: string | null;
  email: string | null;
  phone: string | null;
  categoryIds: string[];
};

/**
 * Name, email or WhatsApp number, class and tracks. Used by /welcome after the
 * first sign-in and by the Profile page to edit.
 */
export function ProfileForm(props: Props) {
  const t = useT();
  const w = t.welcome;
  const locale = useLocale();
  const [state, action, pending] = useActionState<ProfileState, FormData>(saveStudentProfile, {});
  const classes = props.categories.filter((c) => c.kind === "class");
  const tracks = props.categories.filter((c) => c.kind === "track");
  const initialClass = classes.find((c) => props.categoryIds.includes(c.id))?.id ?? "";
  const [classId, setClassId] = useState(initialClass);
  const nameOf = (c: Category) => (locale === "hi" && c.name_hi ? c.name_hi : c.name);

  return (
    <div className="flex flex-col gap-5">
      <form action={action} className="flex flex-col gap-4">
        <input type="hidden" name="mode" value={props.mode} />
        <input type="hidden" name="next" value={props.next ?? "/dashboard"} />
        <input type="hidden" name="classId" value={classId} />
        <label className={label}>
          {w.name}
          <input name="name" defaultValue={props.name} placeholder={w.namePh} maxLength={80} autoComplete="name" className={field} />
        </label>
        {props.signInEmail ? (
          <ReadOnly title={w.email} value={props.signInEmail} />
        ) : (
          <label className={label}>
            {w.emailOptional}
            <input name="email" type="email" defaultValue={props.email ?? ""} autoComplete="email" className={field} />
          </label>
        )}

        <fieldset>
          <legend className={label}>{w.yourClass}</legend>
          <div className="mt-2 flex flex-wrap gap-2">
            {classes.map((c) => (
              <button
                key={c.id}
                type="button"
                aria-pressed={classId === c.id}
                onClick={() => setClassId(c.id)}
                className={`h-10 rounded-full border px-4 text-[14px] font-medium transition-colors ${
                  classId === c.id ? "border-ab-ink bg-ab-ink text-white" : "border-ab-rule-strong bg-ab-panel text-ab-ink hover:border-ab-ink"
                }`}
              >
                {nameOf(c)}
              </button>
            ))}
          </div>
        </fieldset>

        {tracks.length ? (
          <fieldset>
            <legend className={label}>{w.alsoFor}</legend>
            <div className="mt-2 flex flex-wrap gap-2">
              {tracks.map((c) => (
                <label key={c.id} className="cursor-pointer">
                  <input type="checkbox" name="track" value={c.id} defaultChecked={props.categoryIds.includes(c.id)} className="peer sr-only" />
                  <span className="inline-flex h-10 items-center rounded-full border border-ab-rule-strong bg-ab-panel px-4 text-[14px] font-medium text-ab-ink transition-colors hover:border-ab-ink peer-checked:border-ab-accent peer-checked:bg-ab-accent-soft peer-focus-visible:ring-2 peer-focus-visible:ring-ab-ink">
                    {nameOf(c)}
                  </span>
                </label>
              ))}
            </div>
          </fieldset>
        ) : null}

        {state.error ? (
          <p role="alert" className="rounded-[10px] border border-[#f3cdc8] bg-ab-danger-soft px-3.5 py-2.5 text-sm text-ab-danger">
            {state.error}
          </p>
        ) : null}
        {state.saved ? <p className="text-sm text-ab-live">{w.saved}</p> : null}

        <button type="submit" disabled={pending} className={`${btn.primary} ${props.mode === "welcome" ? "!h-12 w-full" : "w-fit"}`}>
          {pending ? w.saving : props.mode === "welcome" ? w.save : w.saveEdit}
        </button>
      </form>

      {props.phone ? <ReadOnly title={w.whatsapp} value={props.phone} /> : <AddWhatsApp />}
    </div>
  );
}

function ReadOnly({ title, value }: { title: string; value: string }) {
  return (
    <div className="rounded-[10px] border border-ab-rule bg-ab-canvas px-3.5 py-2.5">
      <p className="text-xs text-ab-ink-3">{title}</p>
      <p className="ab-num mt-0.5 text-[15px] text-ab-ink">{value}</p>
    </div>
  );
}

/** Adds a verified WhatsApp number; an account that already has it joins this one. */
function AddWhatsApp() {
  const w = useT().welcome;
  const [open, setOpen] = useState(false);
  const [state, action, pending] = useActionState<LinkState, FormData>(linkWhatsApp, {});
  const [editing, setEditing] = useState(false);
  const codeStep = state.sent && !editing && !state.done;

  if (state.done) {
    return <p className="rounded-[10px] bg-ab-live-soft px-3.5 py-2.5 text-sm text-ab-live">{state.merged ? w.merged : w.added}</p>;
  }
  if (!open) {
    return (
      <button type="button" onClick={() => setOpen(true)} className={`${btn.secondary} w-full`}>
        {w.addWhatsapp}
      </button>
    );
  }
  return (
    <form
      action={(fd) => {
        setEditing(false);
        action(fd);
      }}
      className="flex flex-col gap-3 rounded-2xl border border-ab-rule p-4"
    >
      <p className="font-medium text-ab-ink">{w.addWhatsapp}</p>
      <p className="text-sm text-ab-ink-3">{w.addWhatsappLead}</p>
      {codeStep ? (
        <>
          <input type="hidden" name="phone" value={state.phone ?? ""} />
          <input type="hidden" name="step" value="verify" />
          <label className={label}>
            {w.code}
            <input name="code" inputMode="numeric" autoComplete="one-time-code" maxLength={6} required className={`${field} ab-num tracking-[0.3em]`} />
          </label>
        </>
      ) : (
        <>
          <input type="hidden" name="step" value="send" />
          <label className={label}>
            {w.whatsapp}
            <div className="mt-1.5 flex h-11 overflow-hidden rounded-[10px] border border-ab-rule-strong bg-ab-panel focus-within:border-ab-ink">
              <span className="ab-num flex items-center border-r border-ab-rule bg-ab-canvas px-3 text-[15px] text-ab-ink-2">+91</span>
              <input name="phone" inputMode="numeric" defaultValue={state.phone ?? ""} required placeholder="98765 43210" className="ab-num min-w-0 flex-1 px-3 text-[15px] outline-none" />
            </div>
          </label>
        </>
      )}
      {state.error ? (
        <p role="alert" className="text-sm text-ab-danger">
          {state.error}
        </p>
      ) : null}
      <button type="submit" disabled={pending} className={btn.primary}>
        {pending ? w.saving : codeStep ? w.verify : w.sendCode}
      </button>
      {codeStep ? (
        <button type="button" onClick={() => setEditing(true)} className="text-sm text-ab-ink-2 hover:text-ab-ink">
          {w.changeNumber}
        </button>
      ) : null}
    </form>
  );
}
