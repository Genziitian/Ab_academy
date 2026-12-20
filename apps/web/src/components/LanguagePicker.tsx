"use client";

import Link from "next/link";
import { btn } from "@/components/ui";
import { useT } from "@/lib/i18n/client";

/** Every course is one Hinglish (Hindi + English) batch: no language to pick. */
export function EnrollButton({ slug }: { slug: string }) {
  const t = useT();
  return (
    <Link href={`/checkout/${slug}`} className={`${btn.primary} ${btn.lg} mt-6 w-full`}>
      {t.course.enrollNow}
    </Link>
  );
}
