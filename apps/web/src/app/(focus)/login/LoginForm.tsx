"use client";

import Link from "next/link";
import { useActionState, useEffect, useRef, useState } from "react";
import { GoogleMark } from "@/components/icons";
import { btn } from "@/components/ui";
import { useT } from "@/lib/i18n/client";
import { sendPhoneOtp, signInWithGoogle, signInWithPassword, verifyPhoneOtp, type LoginState } from "./actions";

const initial: LoginState = {};

/** Also used by the staff sign-in at /access. */
export const input =
  "h-12 rounded-[10px] border border-ab-rule-strong bg-ab-panel px-3.5 text-[15px] font-normal text-ab-ink outline-none focus:border-ab-ink";
export const primaryButton = `${btn.primary} !h-12 w-full`;

/**
 * Sign in with WhatsApp: Supabase phone sign-in, with the code delivered on
 * WhatsApp by the Send SMS hook. On unless NEXT_PUBLIC_PHONE_LOGIN is "false",
 * which shows it as "Coming soon" with Google as the main button.
 */
const PHONE_LOGIN = process.env.NEXT_PUBLIC_PHONE_LOGIN !== "false";

/** A new code can be asked for a minute after the last one. */
const RESEND_SECONDS = 60;

/** Student sign-in: phone OTP, Google, or email for academy-made accounts. */
export function LoginForm({ next, demo }: { next: string; demo: boolean }) {
  const t = useT();
  const l = t.login;
  const [sendState, sendAction, sending] = useActionState(sendPhoneOtp, initial);
  const [verifyState, verifyAction, verifying] = useActionState(verifyPhoneOtp, initial);
  const [googleState, googleAction, googlePending] = useActionState(signInWithGoogle, initial);
  // Lets "Change number" step back even after a code was sent.
  const [editingPhone, setEditingPhone] = useState(false);

  const otpStep = !editingPhone && Boolean(sendState.sent);
  const phone = sendState.phone ?? "";
  const error = otpStep ? (sendState.error ?? verifyState.error) : (sendState.error ?? googleState.error);

  return (
    <>
      <h2 className="ab-title text-[30px]">{otpStep ? l.otpTitle : l.title}</h2>
      <p className="mt-2 text-[15px] text-ab-ink-2">{otpStep ? l.sentTo(formatPhone(phone)) : PHONE_LOGIN ? l.sub : l.subGoogle}</p>

      {otpStep ? (
        <form action={verifyAction} className="mt-8">
          <input type="hidden" name="phone" value={phone} />
          <input type="hidden" name="next" value={next} />
          <OtpBoxes />
          <ErrorNote message={error} />
          <button type="submit" disabled={verifying} className={`mt-4 ${primaryButton}`}>
            {verifying ? l.verifying : l.verify}
          </button>
          <div className="mt-3 flex items-center justify-between gap-3 text-sm">
            <button type="button" onClick={() => setEditingPhone(true)} className="text-ab-ink-2 hover:text-ab-ink">
              {l.changeNumber}
            </button>
            <ResendButton
              key={sendState.sentAt ?? 0}
              disabled={sending}
              onResend={() => {
                const data = new FormData();
                data.set("phone", phone);
                data.set("resend", "1");
                sendAction(data);
              }}
            />
          </div>
          <p className="mt-3 text-center text-xs text-ab-ink-3">{l.resendLimit}</p>
        </form>
      ) : !PHONE_LOGIN ? (
        <>
          <form action={googleAction} className="mt-8">
            <input type="hidden" name="next" value={next} />
            <button type="submit" disabled={googlePending || demo} className={`${primaryButton} gap-2.5`}>
              <span className="flex size-6 items-center justify-center rounded-full bg-white">
                <GoogleMark />
              </span>
              {googlePending ? l.redirecting : l.google}
            </button>
          </form>
          <ErrorNote message={googleState.error} />

          <div
            aria-disabled="true"
            className="mt-3 flex h-12 w-full items-center justify-center gap-2.5 rounded-[10px] border border-dashed border-ab-rule-strong text-[15px] text-ab-ink-3"
          >
            {l.mobileSoon}
            <span className="rounded-full bg-ab-canvas px-2 py-0.5 text-[11px] font-medium uppercase tracking-wide text-ab-ink-2">
              {l.soon}
            </span>
          </div>

          {demo ? <DemoNote /> : <EmailLogin next={next} />}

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
        </>
      ) : (
        <>
          <form
            action={(formData) => {
              setEditingPhone(false);
              sendAction(formData);
            }}
            className="mt-8"
          >
            <p className="mb-3 flex items-center gap-2 text-[15px] font-semibold text-ab-ink">
              <WhatsAppMark />
              {l.whatsappTitle}
            </p>
            <label className="flex flex-col gap-1.5 text-sm font-medium text-ab-ink">
              {l.mobile}
              <div className="flex h-12 overflow-hidden rounded-[10px] border border-ab-rule-strong bg-ab-panel focus-within:border-ab-ink">
                <span className="ab-num flex items-center border-r border-ab-rule bg-ab-canvas px-3.5 text-[15px] text-ab-ink-2">+91</span>
                <input
                  name="phone"
                  inputMode="numeric"
                  autoComplete="tel-national"
                  required
                  placeholder="98765 43210"
                  className="ab-num min-w-0 flex-1 px-3.5 text-[15px] font-normal outline-none"
                />
              </div>
            </label>
            <ErrorNote message={error} />
            {demo ? (
              <Link href={next} className={`mt-3.5 ${primaryButton}`}>
                {l.continueDemo}
              </Link>
            ) : (
              <button type="submit" disabled={sending} className={`mt-3.5 ${primaryButton}`}>
                {sending ? l.sending : l.sendOtp}
              </button>
            )}
          </form>

          <div className="my-6 flex items-center gap-3" aria-hidden>
            <span className="h-px flex-1 bg-ab-rule" />
            <span className="text-xs text-ab-ink-3">{l.or}</span>
            <span className="h-px flex-1 bg-ab-rule" />
          </div>

          <form action={googleAction}>
            <input type="hidden" name="next" value={next} />
            <button type="submit" disabled={googlePending || demo} className={`${btn.secondary} !h-12 w-full`}>
              <GoogleMark />
              {googlePending ? l.redirecting : l.google}
            </button>
          </form>

          {demo ? null : <EmailLogin next={next} />}
          {demo ? <DemoNote /> : null}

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
        </>
      )}
    </>
  );
}

/**
 * Email + password, for accounts the academy creates (such as the Google Play
 * review account). Folded away: students sign in with phone or Google.
 */
function EmailLogin({ next }: { next: string }) {
  const l = useT().login;
  const [state, action, pending] = useActionState(signInWithPassword, initial);
  return (
    <details className="group mt-5" open={Boolean(state.error)}>
      <summary className="mx-auto w-fit cursor-pointer list-none text-sm text-ab-ink-2 underline decoration-ab-rule-strong underline-offset-4 hover:text-ab-ink">
        {l.emailToggle}
      </summary>
      <form action={action} className="mt-4 flex flex-col gap-3">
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
          {pending ? l.signingIn : l.signIn}
        </button>
        <p className="text-center text-xs text-ab-ink-3">{l.emailNote}</p>
      </form>
    </details>
  );
}

/** "Send a new code" after a one-minute countdown. Remounted (by key) after
 *  every send, so the countdown restarts. */
function ResendButton({ onResend, disabled }: { onResend: () => void; disabled: boolean }) {
  const l = useT().login;
  const [left, setLeft] = useState(RESEND_SECONDS);
  useEffect(() => {
    if (left <= 0) return;
    const id = setTimeout(() => setLeft((s) => s - 1), 1000);
    return () => clearTimeout(id);
  }, [left]);
  if (left > 0) return <span className="ab-num text-ab-ink-3">{l.resendIn(left)}</span>;
  return (
    <button type="button" disabled={disabled} onClick={onResend} className="font-medium text-ab-ink underline underline-offset-4 disabled:opacity-50">
      {l.resend}
    </button>
  );
}

function WhatsAppMark() {
  return (
    <svg viewBox="0 0 24 24" width="18" height="18" aria-hidden fill="#1FA855">
      <path d="M12 2a10 10 0 0 0-8.6 15.1L2 22l5-1.3A10 10 0 1 0 12 2Zm0 18.2a8.2 8.2 0 0 1-4.2-1.2l-.3-.2-3 .8.8-2.9-.2-.3A8.2 8.2 0 1 1 12 20.2Zm4.5-6.1c-.2-.1-1.5-.7-1.7-.8-.2-.1-.4-.1-.6.1l-.8 1c-.1.2-.3.2-.5.1a6.7 6.7 0 0 1-3.3-2.9c-.3-.4.2-.4.7-1.3.1-.2 0-.3 0-.4l-.8-1.8c-.2-.5-.4-.4-.6-.4h-.5a1 1 0 0 0-.7.3 3 3 0 0 0-.9 2.2 5.2 5.2 0 0 0 1.1 2.7 11.8 11.8 0 0 0 4.5 4c1.7.7 2.3.8 3.2.6.5-.1 1.5-.6 1.7-1.2.2-.6.2-1.1.2-1.2-.1-.1-.3-.2-.5-.3Z" />
    </svg>
  );
}

/** Six single-digit boxes that auto-advance, accept a pasted code and send
 *  the form once all six are in. */
function OtpBoxes() {
  const l = useT().login;
  const [digits, setDigits] = useState(["", "", "", "", "", ""]);
  const refs = useRef<(HTMLInputElement | null)[]>([]);

  function setAt(index: number, value: string) {
    const clean = value.replace(/\D/g, "");
    if (clean.length > 1) {
      // Pasted the whole code.
      const next = clean.slice(0, 6).split("");
      setDigits([...next, ...Array(6 - next.length).fill("")]);
      refs.current[Math.min(next.length, 5)]?.focus();
      return;
    }
    setDigits((prev) => prev.map((d, i) => (i === index ? clean : d)));
    if (clean && index < 5) refs.current[index + 1]?.focus();
  }

  // Verify as soon as the sixth digit is in.
  const code = digits.join("");
  const submitted = useRef("");
  useEffect(() => {
    if (code.length === 6 && submitted.current !== code) {
      submitted.current = code;
      refs.current[0]?.form?.requestSubmit();
    }
  }, [code]);

  return (
    <>
      <input type="hidden" name="token" value={digits.join("")} />
      <div className="flex gap-2">
        {digits.map((digit, index) => (
          <input
            key={index}
            ref={(el) => {
              refs.current[index] = el;
            }}
            value={digit}
            inputMode="numeric"
            autoComplete={index === 0 ? "one-time-code" : "off"}
            aria-label={l.digit(index + 1)}
            autoFocus={index === 0}
            onChange={(e) => setAt(index, e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Backspace" && !digit && index > 0) refs.current[index - 1]?.focus();
            }}
            className="ab-num h-14 min-w-0 flex-1 rounded-[10px] border border-ab-rule-strong bg-ab-panel text-center text-[22px] font-medium text-ab-ink outline-none focus:border-ab-ink"
          />
        ))}
      </div>
    </>
  );
}

export function ErrorNote({ message }: { message?: string }) {
  if (!message) return null;
  return (
    <p role="alert" className="mt-3 rounded-[10px] border border-[#f3cdc8] bg-ab-danger-soft px-3.5 py-2.5 text-sm text-ab-danger">
      {message}
    </p>
  );
}

export function DemoNote() {
  const l = useT().login;
  return (
    <p className="mt-5 rounded-[10px] border border-ab-rule bg-ab-canvas px-3.5 py-3 text-xs leading-[1.5] text-ab-ink-2">
      <strong className="font-medium text-ab-ink">{l.demoTitle}</strong> {l.demoBody}
    </p>
  );
}

function formatPhone(phone: string) {
  const digits = phone.replace(/^\+91/, "");
  return digits.length === 10 ? `+91 ${digits.slice(0, 5)} ${digits.slice(5)}` : phone;
}
