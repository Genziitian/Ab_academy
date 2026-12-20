import Link from "next/link";
import { redirect } from "next/navigation";
import { BrandMark, Wordmark } from "@/components/icons";
import { LanguageSwitch } from "@/components/LanguageSwitch";
import { ProfileForm } from "@/components/portal/ProfileForm";
import { Steps } from "../login/LoginForm";
import { getT } from "@/lib/i18n/server";
import { getActiveCategories } from "@/lib/portal/categories";
import { getStudent, isPortalDemo } from "@/lib/portal/student";
import { safeNext } from "@/lib/safe-next";
import { getSessionUser } from "@/lib/supabase/server";

export const metadata = { title: "Complete your profile", robots: { index: false, follow: false } };

/** "Complete your profile", once after the first sign-in. */
export default async function WelcomePage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  if (isPortalDemo()) redirect("/dashboard");
  const [{ next }, student, categories, user, { t }] = await Promise.all([
    searchParams,
    getStudent(),
    getActiveCategories(),
    getSessionUser(),
    getT(),
  ]);
  const w = t.welcome;
  const savedName = student.needsProfile && student.name === (user?.email ?? "") ? "" : student.name;

  return (
    <div className="ab flex min-h-screen flex-1 flex-col bg-ab-canvas px-5 py-6 sm:px-10">
      <div className="flex items-center justify-between gap-4">
        <Link href="/" className="flex items-center gap-2.5" aria-label={t.common.brand}>
          <BrandMark size={36} />
          <Wordmark />
        </Link>
        <LanguageSwitch />
      </div>
      <div className="ab-rise mx-auto w-full max-w-[560px] flex-1 py-8 sm:py-12">
        <Steps active={2} />
        <h1 className="ab-title text-[30px] sm:text-[34px]">{w.title}</h1>
        <p className="mt-2 text-[15px] text-ab-ink-2">{w.lead}</p>
        <div className="mt-8">
          <ProfileForm
            mode="welcome"
            next={safeNext(next, "/dashboard")}
            categories={categories}
            name={savedName === "Student" ? "" : savedName}
            signInEmail={user?.email || null}
            email={student.email}
            phone={student.phone}
            categoryIds={student.categoryIds}
          />
        </div>
      </div>
    </div>
  );
}
