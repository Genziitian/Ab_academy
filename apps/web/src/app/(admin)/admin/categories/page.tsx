import Link from "next/link";
import { Card, EmptyRow, PageHeader } from "@/components/admin/AdminChrome";
import { ConfirmDelete } from "@/components/admin/Dialog";
import { CheckboxField, Field, SelectField, SubmitButton } from "@/components/admin/Fields";
import type { Category } from "@/lib/portal/categories";
import { createServerClient } from "@/lib/supabase/server";
import { deleteCategoryAction, saveCategoryAction } from "./actions";

export const metadata = { title: "Categories" };

type Row = Category & { courses: number; students: number };

async function listAll(): Promise<Row[]> {
  const supabase = await createServerClient();
  if (!supabase) return [];
  const [{ data: cats }, { data: courseLinks }, { data: studentLinks }] = await Promise.all([
    supabase.from("categories").select("id, slug, name, name_hi, kind, class_level, sort_order, is_active").order("sort_order").order("name"),
    supabase.from("course_categories").select("category_id"),
    supabase.from("student_categories").select("category_id"),
  ]);
  const count = (rows: { category_id: string }[] | null, id: string) => (rows ?? []).filter((r) => r.category_id === id).length;
  return ((cats ?? []) as Category[]).map((c) => ({ ...c, courses: count(courseLinks, c.id), students: count(studentLinks, c.id) }));
}

export default async function AdminCategoriesPage({ searchParams }: { searchParams: Promise<{ edit?: string }> }) {
  const [{ edit }, rows] = await Promise.all([searchParams, listAll()]);
  const editing = edit ? rows.find((r) => r.id === edit) : undefined;
  const groups: [string, Row[]][] = [
    ["Classes", rows.filter((r) => r.kind === "class")],
    ["Tracks (Bihar Board, Reasoning, competitive exams…)", rows.filter((r) => r.kind === "track")],
  ];

  return (
    <>
      <PageHeader
        title="Categories"
        description="Classes and tracks students choose in “Complete your profile”. Tag courses with them (Courses → edit) and each student sees the courses for their class first. Changes show in the app and website right away, no app update needed."
      />
      <div className="grid grid-cols-1 gap-4 [&>*]:min-w-0 lg:grid-cols-[1.4fr_1fr]">
        <div className="space-y-4">
          {groups.map(([title, list]) => (
            <Card key={title}>
              <h2 className="mb-3 font-semibold text-navy">{title}</h2>
              {list.length === 0 ? (
                <EmptyRow>None yet.</EmptyRow>
              ) : (
                <ul className="divide-y divide-border">
                  {list.map((c) => (
                    <li key={c.id} className="flex flex-wrap items-center gap-3 py-3">
                      <div className="min-w-0 flex-1">
                        <p className="font-medium text-navy">
                          {c.name}
                          {c.name_hi ? <span className="ml-2 text-sm font-normal text-muted">{c.name_hi}</span> : null}
                        </p>
                        <p className="mt-0.5 text-xs text-muted">
                          order {c.sort_order} · {c.courses} course{c.courses === 1 ? "" : "s"} · {c.students} student{c.students === 1 ? "" : "s"}
                        </p>
                      </div>
                      <span className={`rounded-full px-2.5 py-1 text-xs font-semibold ${c.is_active ? "bg-success/15 text-success" : "bg-surface-soft text-muted"}`}>
                        {c.is_active ? "shown" : "hidden"}
                      </span>
                      <Link href={`/admin/categories?edit=${c.id}`} className="text-xs font-medium text-primary hover:underline">
                        Edit
                      </Link>
                      <ConfirmDelete
                        action={deleteCategoryAction}
                        fields={{ id: c.id }}
                        title="Delete this category?"
                        message={<><strong className="text-coal">{c.name}</strong> will be removed from courses and student profiles. To keep it but stop showing it, untick “Shown to students” instead.</>}
                        confirmLabel="Delete category"
                      />
                    </li>
                  ))}
                </ul>
              )}
            </Card>
          ))}
        </div>

        <Card className="h-fit">
          <h2 className="mb-1 font-semibold text-navy">{editing ? "Edit category" : "New category"}</h2>
          <p className="mb-4 text-xs text-muted">Students pick one class, and any number of tracks.</p>
          <form action={saveCategoryAction} className="space-y-3" key={editing?.id ?? "new"}>
            {editing ? <input type="hidden" name="id" value={editing.id} /> : null}
            <Field label="Name (English)" name="name" defaultValue={editing?.name} placeholder="Bihar Board" required />
            <Field label="Name (Hindi)" name="nameHi" defaultValue={editing?.name_hi ?? ""} placeholder="बिहार बोर्ड" />
            <div className="grid grid-cols-2 gap-3">
              <SelectField
                label="Type"
                name="kind"
                defaultValue={editing?.kind ?? "track"}
                options={[
                  { value: "class", label: "Class" },
                  { value: "track", label: "Track" },
                ]}
              />
              <Field label="Class number" name="classLevel" type="number" min="1" defaultValue={editing?.class_level ?? ""} hint="Only for a class, e.g. 10" />
            </div>
            <Field label="Order" name="sortOrder" type="number" defaultValue={editing?.sort_order ?? (rows.length + 1) * 10} hint="Lower shows first" />
            <CheckboxField label="Shown to students" name="isActive" defaultChecked={editing?.is_active ?? true} />
            <div className="flex items-center gap-3 pt-2">
              <SubmitButton>{editing ? "Save changes" : "Add category"}</SubmitButton>
              {editing ? (
                <Link href="/admin/categories" className="text-sm text-muted hover:underline">
                  Cancel
                </Link>
              ) : null}
            </div>
          </form>
        </Card>
      </div>
    </>
  );
}
