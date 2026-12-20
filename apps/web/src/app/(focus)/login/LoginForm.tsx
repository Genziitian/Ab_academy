"use client";

import Link from "next/link";
import { useActionState, useCallback, useRef, useState } from "react";
import { GoogleMark } from "@/components/icons";
import { OtpInput, ResendTimer } from "@/components/OtpInput";
import { Spinner, WhatsAppIcon } from "@/components/auth-bits";
import { btn } from "@/components/ui";
import { useT } from "@/lib/i18n/client";
import { sendPhoneOtp, signInWithGoogle, signInWithPassword, verifyPhoneOtp, type LoginState } from "./actions";

const initial: LoginState = {};

/** Also used by the staff sign-in at /access. */
export const input =
  "h-12 rounded-xl border border-ab-rule-strong bg-ab-panel px-3.5 text-[15px] font-normal text-ab-ink outline-none transition-all focus:border-ab-ink focus:shadow-[0_0_0_3px_rgba(23,21,17,0.08)]";
export const primaryButton = `${btn.primary} !h-12 w-full !rounded-xl`;

/**
 * Sign in with WhatsApp: Supabase phone sign-in, with the code delivered on
 * WhatsApp by the Send SMS hook. On unless NEXT_PUBLIC_PHONE_LOGIN is "false".
 */
const PHONE_LOGIN = process.env.NEXT_PUBLIC_PHONE_LOGIN !== "false";

type Mode = "login" | "signup";

/**
 * Two tabs. "Log in": WhatsApp code (existing numbers only), Google, or email
 * and password. "Create account": WhatsApp code or Google; the account exists
 * only once the code is verified, then "Complete your profile" follows.
 */
export function LoginForm({ next, demo, initialMode = "login" }: { next: string; demo: boolean; initialMode?: Mode }) {
  const l = useT().login;
  const [mode, setMode] = useState<Mode>(initialMode);
  const [sendState, sendAction, sending] = useActionState(sendPhoneOtp, initial);
  const [verifyState, verifyAction, verifying] = useActionState(verifyPhoneOtp, initial);
  const [googleState, googleAction, googlePending] = useActionState(signInWithGoogle, initial);
  // "Change number" or a tab switch steps back by dismissing this send result.
  const [dismissed, setDismissed] = useState<LoginState | null>(null);
  const [phoneInput, setPhoneInput] = useState("");
  const [code, setCode] = useState("");
  const verifyForm = useRef<HTMLFormElement>(null);

  const otpStep = PHONE_LOGIN && Boolean(sendState.sent) && sendState !== dismissed;
  const phone = sendState.phone ?? "";
  const signup = mode === "signup";

  const switchMode = (m: Mode) => {
    setMode(m);
    setDismissed(sendState);
    setCode("");
  };

  const submitCode = useCallback(() => {
    verifyForm.current?.requestSubmit();
  }, []);

  return (
    <div className="ab-rise">
      {/* Tabs */}
      <div role="tablist" className="mb-7 grid grid-cols-2 rounded-xl bg-ab-tray p-1">
        {(["login", "signup"] as const).map((m) => (
          <button
            key={m}
            type="button"
            role="tab"
            aria-selected={mode === m}
            onClick={() => switchMode(m)}
            className={`h-10 rounded-lg text-[15px] font-medium transition-all ${
              mode === m ? "bg-ab-panel text-ab-ink shadow-sm" : "text-ab-ink-2 hover:text-ab-ink"
            }`}
          >
            {m === "login" ? l.tabLogin : l.tabSignup}
          </button>
        ))}
      </div>

      {signup ? <Steps active={1} /> : null}

      {otpStep ? (
        <div key={`otp-${sendState.sentAt}`} className="ab-rise">
          <span className="mb-4 flex size-12 items-center justify-center rounded-2xl bg-[#e7f6ec]">
            <WhatsAppIcon size={26} />
          </span>
          <h2 className="ab-title text-[28px]">{l.otpTitle}</h2>
          <p className="mt-2 text-[15px] text-ab-ink-2">
            {l.sentTo(formatPhone(phone))}{" "}
            <button type="button" onClick={() => setDismissed(sendState)} className="font-medium text-ab-ink underline underline-offset-4">
              {l.changeNumber}
            </button>
          </p>

          <form ref={verifyForm} action={verifyAction} className="mt-7">
            <input type="hidden" name="phone" value={phone} />
            <input type="hidden" name="next" value={next} />
            <OtpInput value={code} onChange={setCode} onComplete={submitCode} name="token" disabled={verifying} label={l.digit} />
            <ErrorNote message={sendState.error ?? verifyState.error} />
            <button type="submit" disabled={verifying || code.length !== 6} className={`mt-5 ${primaryButton}`}>
              {verifying ? <Spinner /> : null}
              {verifying ? l.verifying : l.verify}
            </button>
          </form>

          <div className="mt-4 flex items-center justify-between gap-3">
            <ResendTimer
              key={sendState.sentAt ?? "resend"}
              disabled={sending}
              waitLabel={l.resendIn}
              resendLabel={l.resend}
              onResend={() => {
                const data = new FormData();
                data.set("phone", phone);
                data.set("intent", mode);
                data.set("resend", "1");
                setCode("");
                sendAction(data);
              }}
            />
          </div>
          <p className="mt-5 rounded-xl bg-ab-canvas px-3.5 py-3 text-xs leading-[1.6] text-ab-ink-2">
            {l.pasteHint} {l.resendLimit}
          </p>
        </div>
      ) : (
        <div key={mode} className="ab-rise">
          <h2 className="ab-title text-[28px]">{signup ? l.signupTitle : l.loginTitle}</h2>
          <p className="mt-2 text-[15px] text-ab-ink-2">{signup ? l.signupSub : l.loginSub}</p>

          {PHONE_LOGIN ? (
            <form action={sendAction} className="mt-7">
              <input type="hidden" name="intent" value={mode} />
              <label className="flex flex-col gap-1.5 text-sm font-medium text-ab-ink">
                {l.mobile}
                <div className="flex h-12 overflow-hidden rounded-xl border border-ab-rule-strong bg-ab-panel transition-all focus-within:border-ab-ink focus-within:shadow-[0_0_0_3px_rgba(23,21,17,0.08)]">
                  <span className="ab-num flex items-center gap-1.5 border-r border-ab-rule bg-ab-canvas px-3.5 text-[15px] text-ab-ink-2">
                    <WhatsAppIcon />
                    +91
                  </span>
                  <input
                    name="phone"
                    value={phoneInput}
                    onChange={(e) => setPhoneInput(e.target.value.replace(/[^\d ]/g, "").slice(0, 11))}
                    inputMode="numeric"
                    autoComplete="tel-national"
                    required
                    autoFocus
                    placeholder="98765 43210"
                    className="ab-num min-w-0 flex-1 px-3.5 text-[16px] font-normal outline-none focus-visible:outline-none"
                  />
                </div>
              </label>
              <ErrorNote message={sendState !== dismissed ? (sendState.error ?? googleState.error) : googleState.error} />
              {demo ? (
                <Link href={next} className={`mt-4 ${primaryButton}`}>
                  {l.continueDemo}
                </Link>
              ) : (
                <button
                  type="submit"
                  disabled={sending || phoneInput.replace(/\D/g, "").length !== 10}
                  className="mt-4 inline-flex h-12 w-full items-center justify-center gap-2 rounded-xl bg-[#168A45] text-[15px] font-medium text-white transition-all hover:bg-[#127339] active:scale-[0.99] disabled:opacity-50"
                >
                  {sending ? <Spinner /> : null}
                  {sending ? l.sending : l.sendOtp}
                </button>
              )}
              {signup ? <p className="mt-3 text-center text-xs text-ab-ink-3">{l.signupNote}</p> : null}
            </form>
          ) : null}

          <div className="my-6 flex items-center gap-3" aria-hidden>
            <span className="h-px flex-1 bg-ab-rule" />
            <span className="text-xs uppercase tracking-wide text-ab-ink-3">{l.or}</span>
            <span className="h-px flex-1 bg-ab-rule" />
          </div>

          <form action={googleAction}>
            <input type="hidden" name="next" value={next} />
            <button type="submit" disabled={googlePending || demo} className={`${btn.secondary} !h-12 w-full !rounded-xl`}>
              {googlePending ? <span aria-hidden className="size-4 animate-spin rounded-full border-2 border-ab-rule-strong border-t-ab-ink" /> : <GoogleMark />}
              {googlePending ? l.redirecting : signup ? l.googleSignup : l.google}
            </button>
          </form>
          {!PHONE_LOGIN ? <ErrorNote message={googleState.error} /> : null}

          {!signup && !demo ? <EmailLogin next={next} /> : null}
          {demo ? <DemoNote /> : null}

          <p className="mt-7 text-center text-sm text-ab-ink-2">
            {signup ? l.haveAccount : l.newHere}{" "}
            <button type="button" onClick={() => switchMode(signup ? "login" : "signup")} className="font-medium text-ab-ink underline underline-offset-4">
              {signup ? l.tabLogin : l.tabSignup}
            </button>
          </p>
        </div>
      )}

      <p className="mt-6 text-center text-xs leading-[1.6] text-ab-ink-3">
        {l.agree}{" "}
        <Link href="/terms" className="text-ab-ink underline underline-offset-2">
          {l.terms}
        </Link>{" "}
        {l.and}{" "}
        <Link href="/privacy" className="text-ab-ink underline underline-offset-2">
          {l.privacy}
        </Link>
        .
      </p>
    </div>
  );
}

/** "1 Verify number — 2 Your profile" for new accounts. */
export function Steps({ active }: { active: 1 | 2 }) {
  const l = useT().login;
  const steps = [l.stepVerify, l.stepProfile];
  return (
    <ol className="mb-6 flex items-center gap-2 text-xs font-medium">
      {steps.map((s, i) => (
        <li key={s} className="flex items-center gap-2">
          <span
            className={`ab-num flex size-6 items-center justify-center rounded-full ${
              i + 1 <= active ? "bg-ab-ink text-white" : "border border-ab-rule-strong text-ab-ink-3"
            }`}
          >
            {i + 1}
          </span>
          <span className={i + 1 <= active ? "text-ab-ink" : "text-ab-ink-3"}>{s}</span>
          {i < steps.length - 1 ? <span className="mx-1 h-px w-8 bg-ab-rule-strong" /> : null}
        </li>
      ))}
    </ol>
  );
}

/** Email + password for existing accounts. Folded away under "Log in". */
function EmailLogin({ next }: { next: string }) {
  const l = useT().login;
  const [state, action, pending] = useActionState(signInWithPassword, initial);
  return (
    <details className="group mt-5" open={Boolean(state.error)}>
      <summary className="mx-auto flex w-fit cursor-pointer list-none items-center gap-1.5 text-sm text-ab-ink-2 hover:text-ab-ink">
        {l.emailLogin}
        <svg viewBox="0 0 16 16" width="12" height="12" aria-hidden className="transition-transform group-open:rotate-180" fill="none" stroke="currentColor" strokeWidth="2">
          <path d="M4 6l4 4 4-4" />
        </svg>
      </summary>
      <form action={action} className="ab-rise mt-4 flex flex-col gap-3">
        <input type="hidden" name="next" value={next} />
        <label className="flex flex-col gap-1.5 text-sm font-medium text-ab-ink">
          {l.email}
          <input name="email" type="email" autoComplete="email" required className={input} />
        </label>
        <label className="flex flex-col gap-1.5 text-sm font-medium text-ab-ink">
          {l.password}
          <input name="password" type="password" autoComplete="current-password" required className={input} />
        </label>
        <ErrorNote message={state.error} />
        <button type="submit" disabled={pending} className={`mt-1 ${primaryButton}`}>
          {pending ? <Spinner /> : null}
          {pending ? l.signingIn : l.signIn}
        </button>
        <p className="text-center text-xs text-ab-ink-3">{l.emailNote}</p>
      </form>
    </details>
  );
}

export function ErrorNote({ message }: { message?: string }) {
  if (!message) return null;
  return (
    <p role="alert" className="ab-rise mt-3 rounded-xl border border-[#f3cdc8] bg-ab-danger-soft px-3.5 py-2.5 text-sm text-ab-danger">
      {message}
    </p>
  );
}

export function DemoNote() {
  const l = useT().login;
  return (
    <p className="mt-5 rounded-xl border border-ab-rule bg-ab-canvas px-3.5 py-3 text-xs leading-[1.5] text-ab-ink-2">
      <strong className="font-medium text-ab-ink">{l.demoTitle}</strong> {l.demoBody}
    </p>
  );
}

function formatPhone(phone: string) {
  const digits = phone.replace(/^\+91/, "");
  return digits.length === 10 ? `+91 ${digits.slice(0, 5)} ${digits.slice(5)}` : phone;
}
