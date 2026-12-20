"use client";

import { useActionState, useCallback, useEffect, useState, useTransition } from "react";
import { Spinner, WhatsAppIcon } from "@/components/auth-bits";
import { OtpInput, ResendTimer } from "@/components/OtpInput";
import { initials } from "@/lib/courses";
import { useLocale, useT } from "@/lib/i18n/client";
import type { Category } from "@/lib/portal/categories";
import {
  saveStudentProfile,
  sendLinkCode,
  verifyLinkCode,
  type LinkState,
  type ProfileState,
} from "@/app/(focus)/welcome/actions";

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

const input =
  "h-12 w-full rounded-xl border border-ab-rule-strong bg-ab-panel px-3.5 text-[15px] text-ab-ink outline-none transition-all placeholder:text-ab-ink-3 focus:border-ab-ink focus:shadow-[0_0_0_3px_rgba(23,21,17,0.08)]";

/**
 * Name, email, WhatsApp number (verified right here), class and tracks. Used
 * by /welcome after the first sign-in and by the Profile page to edit.
 */
export function ProfileForm(props: Props) {
  const w = useT().welcome;
  const locale = useLocale();
  const [state, action, pending] = useActionState<ProfileState, FormData>(saveStudentProfile, {});
  const classes = props.categories.filter((c) => c.kind === "class");
  const tracks = props.categories.filter((c) => c.kind === "track");
  const [name, setName] = useState(props.name);
  const [classId, setClassId] = useState(classes.find((c) => props.categoryIds.includes(c.id))?.id ?? "");
  const [picked, setPicked] = useState(() => new Set(props.categoryIds.filter((id) => tracks.some((t) => t.id === id))));
  const nameOf = (c: Category) => (locale === "hi" && c.name_hi ? c.name_hi : c.name);
  const welcome = props.mode === "welcome";

  return (
    <form action={action} className="flex flex-col gap-4">
      <input type="hidden" name="mode" value={props.mode} />
      <input type="hidden" name="next" value={props.next ?? "/dashboard"} />
      <input type="hidden" name="classId" value={classId} />
      {[...picked].map((id) => (
        <input key={id} type="hidden" name="track" value={id} />
      ))}

      {/* About you */}
      <Section step={welcome ? 1 : undefined} title={w.aboutYou}>
        <div className="flex items-center gap-4">
          <span className="flex size-14 shrink-0 items-center justify-center rounded-full bg-ab-accent-soft text-lg font-semibold text-ab-accent-ink transition-all">
            {initials(name) || "AB"}
          </span>
          <label className="block flex-1">
            <span className="text-sm font-medium text-ab-ink">{w.name}</span>
            <input
              name="name"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder={w.namePh}
              maxLength={80}
              autoComplete="name"
              className={`mt-1.5 ${input}`}
            />
          </label>
        </div>
        {props.signInEmail ? (
          <Verified label={w.email} value={props.signInEmail} badge={w.verified} />
        ) : (
          <label className="block">
            <span className="text-sm font-medium text-ab-ink">{w.emailOptional}</span>
            <input name="email" type="email" defaultValue={props.email ?? ""} placeholder="you@example.com" autoComplete="email" className={`mt-1.5 ${input}`} />
          </label>
        )}
      </Section>

      {/* WhatsApp */}
      <Section step={welcome ? 2 : undefined} title={w.whatsapp} hint={props.phone ? undefined : w.whatsappHint}>
        {props.phone ? <Verified label={w.whatsapp} value={formatPhone(props.phone)} badge={w.verified} /> : <WhatsAppVerify />}
      </Section>

      {/* Class and tracks */}
      <Section step={welcome ? 3 : undefined} title={w.yourClass}>
        <div className="flex flex-wrap gap-2">
          {classes.map((c) => (
            <Chip key={c.id} selected={classId === c.id} onClick={() => setClassId(c.id)}>
              {nameOf(c)}
            </Chip>
          ))}
        </div>
        {tracks.length ? (
          <div>
            <p className="mb-2 text-sm font-medium text-ab-ink">{w.alsoFor}</p>
            <div className="flex flex-wrap gap-2">
              {tracks.map((c) => (
                <Chip
                  key={c.id}
                  multi
                  selected={picked.has(c.id)}
                  onClick={() =>
                    setPicked((prev) => {
                      const next = new Set(prev);
                      if (next.has(c.id)) next.delete(c.id);
                      else next.add(c.id);
                      return next;
                    })
                  }
                >
                  {nameOf(c)}
                </Chip>
              ))}
            </div>
          </div>
        ) : null}
      </Section>

      {state.error ? (
        <p role="alert" className="ab-rise rounded-xl border border-[#f3cdc8] bg-ab-danger-soft px-4 py-3 text-sm text-ab-danger">
          {state.error}
        </p>
      ) : null}
      {state.saved ? <p className="ab-rise rounded-xl bg-ab-live-soft px-4 py-3 text-sm text-ab-live">{w.saved}</p> : null}

      <div className={welcome ? "pt-1" : ""}>
        <button
          type="submit"
          disabled={pending}
          className={`inline-flex h-12 items-center justify-center gap-2 rounded-xl bg-ab-ink px-6 text-[15px] font-medium text-white transition-all hover:bg-black active:scale-[0.99] disabled:opacity-60 ${welcome ? "w-full" : ""}`}
        >
          {pending ? <Spinner /> : null}
          {pending ? w.saving : welcome ? w.save : w.saveEdit}
        </button>
      </div>
    </form>
  );
}

function Section({ step, title, hint, children }: { step?: number; title: string; hint?: string; children: React.ReactNode }) {
  return (
    <section className="rounded-2xl border border-ab-rule bg-ab-panel p-5 sm:p-6">
      <div className="mb-4 flex items-center gap-2.5">
        {step ? (
          <span className="ab-num flex size-6 items-center justify-center rounded-full bg-ab-ink text-xs font-semibold text-white">{step}</span>
        ) : null}
        <h2 className="text-[16px] font-semibold text-ab-ink">{title}</h2>
      </div>
      {hint ? <p className="-mt-2 mb-4 text-sm text-ab-ink-3">{hint}</p> : null}
      <div className="flex flex-col gap-4">{children}</div>
    </section>
  );
}

function Chip({ selected, multi, onClick, children }: { selected: boolean; multi?: boolean; onClick: () => void; children: React.ReactNode }) {
  return (
    <button
      type="button"
      aria-pressed={selected}
      onClick={onClick}
      className={`inline-flex h-11 items-center gap-1.5 rounded-full border px-4 text-[14px] font-medium transition-all active:scale-[0.97] ${
        selected
          ? multi
            ? "border-ab-accent bg-ab-accent-soft text-ab-accent-ink"
            : "border-ab-ink bg-ab-ink text-white shadow-sm"
          : "border-ab-rule-strong bg-ab-panel text-ab-ink hover:border-ab-ink"
      }`}
    >
      {selected ? <CheckIcon /> : multi ? <PlusIcon /> : null}
      {children}
    </button>
  );
}

function Verified({ label, value, badge }: { label: string; value: string; badge: string }) {
  return (
    <div className="ab-rise flex items-center justify-between gap-3 rounded-xl border border-ab-rule bg-ab-canvas px-4 py-3">
      <div className="min-w-0">
        <p className="text-xs text-ab-ink-3">{label}</p>
        <p className="ab-num mt-0.5 truncate text-[15px] text-ab-ink">{value}</p>
      </div>
      <span className="inline-flex shrink-0 items-center gap-1 rounded-full bg-ab-live-soft px-2.5 py-1 text-xs font-semibold text-ab-live">
        <CheckIcon />
        {badge}
      </span>
    </div>
  );
}

/** Number → "Verify" → code boxes appear right here → verified. */
function WhatsAppVerify() {
  const w = useT().welcome;
  const l = useT().login;
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [state, setState] = useState<LinkState>({});
  const [sentAt, setSentAt] = useState(0);
  const [busy, start] = useTransition();
  const codeStep = Boolean(state.sent) && !state.done;
  const digits = phone.replace(/\D/g, "");

  // Wake the code sender up while the student types, so "Verify" is quick.
  useEffect(() => {
    const base = process.env.NEXT_PUBLIC_SUPABASE_URL;
    if (base) fetch(`${base}/functions/v1/account-link?forceFunctionRegion=ap-northeast-2`).catch(() => {});
  }, []);

  const send = () =>
    start(async () => {
      const r = await sendLinkCode(state.sent ? (state.phone ?? digits) : digits);
      setState(r);
      if (r.sent) {
        setCode("");
        setSentAt(Date.now());
      }
    });

  const verify = useCallback(
    (value: string) =>
      start(async () => {
        const r = await verifyLinkCode(state.phone ?? digits, value);
        setState(r);
        if (r.error) setCode("");
      }),
    [state.phone, digits],
  );

  if (state.done) {
    return (
      <div className="ab-rise flex flex-col gap-2">
        <Verified label={w.whatsapp} value={formatPhone(state.phone ?? "")} badge={w.verified} />
        <p className="text-sm text-ab-live">{state.merged ? w.merged : w.added}</p>
      </div>
    );
  }

  if (codeStep) {
    return (
      <div className="ab-rise flex flex-col gap-3">
        <p className="text-sm text-ab-ink-2">
          {w.codeSentTo(formatPhone(state.phone ?? ""))}{" "}
          <button
            type="button"
            onClick={() => {
              setState({ phone: state.phone });
              setCode("");
            }}
            className="font-medium text-ab-ink underline underline-offset-4"
          >
            {w.changeNumber}
          </button>
        </p>
        <OtpInput value={code} onChange={setCode} onComplete={verify} disabled={busy} label={l.digit} />
        {state.error ? (
          <p role="alert" className="text-sm text-ab-danger">
            {state.error}
          </p>
        ) : null}
        <div className="flex flex-wrap items-center justify-between gap-3">
          <ResendTimer key={sentAt} onResend={send} disabled={busy} waitLabel={l.resendIn} resendLabel={l.resend} />
          <button
            type="button"
            disabled={busy || code.length !== 6}
            onClick={() => verify(code)}
            className="inline-flex h-11 items-center gap-2 rounded-xl bg-ab-ink px-5 text-[15px] font-medium text-white transition-all hover:bg-black disabled:opacity-50"
          >
            {busy ? <Spinner /> : null}
            {busy ? w.verifying : w.verify}
          </button>
        </div>
        <p className="text-xs text-ab-ink-3">{w.pasteHint}</p>
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-2">
      <div className="flex gap-2 max-sm:flex-col">
        <div className="flex h-12 flex-1 overflow-hidden rounded-xl border border-ab-rule-strong bg-ab-panel transition-all focus-within:border-ab-ink focus-within:shadow-[0_0_0_3px_rgba(23,21,17,0.08)]">
          <span className="ab-num flex items-center gap-1.5 border-r border-ab-rule bg-ab-canvas px-3 text-[15px] text-ab-ink-2">
            <WhatsAppIcon />
            +91
          </span>
          <input
            value={phone}
            onChange={(e) => setPhone(e.target.value.replace(/[^\d ]/g, "").slice(0, 11))}
            onKeyDown={(e) => {
              if (e.key === "Enter") {
                e.preventDefault();
                if (digits.length === 10) send();
              }
            }}
            inputMode="numeric"
            autoComplete="tel-national"
            placeholder="98765 43210"
            aria-label={w.whatsapp}
            className="ab-num min-w-0 flex-1 px-3 text-[16px] outline-none focus-visible:outline-none"
          />
        </div>
        <button
          type="button"
          disabled={busy || digits.length !== 10}
          onClick={send}
          className="inline-flex h-12 items-center justify-center gap-2 rounded-xl bg-[#168A45] px-5 text-[15px] font-medium text-white transition-all hover:bg-[#127339] active:scale-[0.99] disabled:opacity-50"
        >
          {busy ? <Spinner /> : null}
          {busy ? w.sending : w.verifyNumber}
        </button>
      </div>
      {state.error ? (
        <p role="alert" className="text-sm text-ab-danger">
          {state.error}
        </p>
      ) : null}
    </div>
  );
}

function formatPhone(p: string) {
  const d = p.replace(/\D/g, "").slice(-10);
  return d.length === 10 ? `+91 ${d.slice(0, 5)} ${d.slice(5)}` : p;
}

function CheckIcon() {
  return (
    <svg viewBox="0 0 16 16" width="14" height="14" aria-hidden fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round">
      <path d="M3.5 8.5l3 3 6-7" />
    </svg>
  );
}

function PlusIcon() {
  return (
    <svg viewBox="0 0 16 16" width="13" height="13" aria-hidden fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
      <path d="M8 3.5v9M3.5 8h9" />
    </svg>
  );
}
