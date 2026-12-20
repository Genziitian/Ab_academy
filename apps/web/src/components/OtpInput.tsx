"use client";

import { useEffect, useRef, useState } from "react";

/**
 * Six code boxes. Typing moves to the next box, Backspace moves back, and a
 * pasted or autofilled code fills them all. [onComplete] fires once per code
 * as soon as all six digits are in.
 */
export function OtpInput({
  value,
  onChange,
  onComplete,
  name,
  disabled,
  autoFocus = true,
  label = (n: number) => `Digit ${n}`,
}: {
  value: string;
  onChange: (code: string) => void;
  onComplete?: (code: string) => void;
  name?: string;
  disabled?: boolean;
  autoFocus?: boolean;
  label?: (n: number) => string;
}) {
  const refs = useRef<(HTMLInputElement | null)[]>([]);
  const fired = useRef("");
  const digits = Array.from({ length: 6 }, (_, i) => value[i] ?? "");

  useEffect(() => {
    if (value.length === 6 && fired.current !== value) {
      fired.current = value;
      onComplete?.(value);
    }
    if (value.length < 6) fired.current = "";
  }, [value, onComplete]);

  function setAt(index: number, raw: string) {
    const clean = raw.replace(/\D/g, "");
    if (clean.length > 1) {
      const code = clean.slice(0, 6);
      onChange(code);
      refs.current[Math.min(code.length, 5)]?.focus();
      return;
    }
    const next = digits.slice();
    next[index] = clean;
    onChange(next.join("").slice(0, 6));
    if (clean && index < 5) refs.current[index + 1]?.focus();
  }

  return (
    <div className="flex gap-2" role="group">
      {name ? <input type="hidden" name={name} value={value} /> : null}
      {digits.map((digit, index) => (
        <input
          key={index}
          ref={(el) => {
            refs.current[index] = el;
          }}
          value={digit}
          disabled={disabled}
          inputMode="numeric"
          autoComplete={index === 0 ? "one-time-code" : "off"}
          aria-label={label(index + 1)}
          autoFocus={autoFocus && index === 0}
          onFocus={(e) => e.target.select()}
          onChange={(e) => setAt(index, e.target.value)}
          onPaste={(e) => {
            const text = e.clipboardData.getData("text");
            if (text.replace(/\D/g, "").length > 1) {
              e.preventDefault();
              setAt(index, text);
            }
          }}
          onKeyDown={(e) => {
            if (e.key === "Backspace" && !digit && index > 0) refs.current[index - 1]?.focus();
            if (e.key === "ArrowLeft" && index > 0) refs.current[index - 1]?.focus();
            if (e.key === "ArrowRight" && index < 5) refs.current[index + 1]?.focus();
          }}
          className={`ab-num h-14 min-w-0 flex-1 rounded-xl border bg-ab-panel text-center text-[22px] font-semibold text-ab-ink outline-none transition-all focus:border-ab-ink focus:shadow-[0_0_0_3px_rgba(23,21,17,0.08)] disabled:opacity-60 ${
            digit ? "border-ab-ink" : "border-ab-rule-strong"
          }`}
        />
      ))}
    </div>
  );
}

/** A countdown, then a "Send a new code" link. Remount it (key) after each
 *  send so the minute starts again. */
export function ResendTimer({
  seconds = 60,
  onResend,
  disabled,
  waitLabel,
  resendLabel,
}: {
  seconds?: number;
  onResend: () => void;
  disabled?: boolean;
  waitLabel: (s: number) => string;
  resendLabel: string;
}) {
  const [left, setLeft] = useState(seconds);
  useEffect(() => {
    if (left <= 0) return;
    const id = setTimeout(() => setLeft((s) => s - 1), 1000);
    return () => clearTimeout(id);
  }, [left]);
  if (left > 0) return <span className="ab-num text-sm text-ab-ink-3">{waitLabel(left)}</span>;
  return (
    <button type="button" disabled={disabled} onClick={onResend} className="text-sm font-medium text-ab-ink underline underline-offset-4 hover:text-ab-accent-ink disabled:opacity-50">
      {resendLabel}
    </button>
  );
}
