import { ModalActions, ModalForm } from "@/components/admin/Dialog";
import { CheckboxField, Field, SelectField, TextAreaField } from "@/components/admin/Fields";
import type { CategoryOption } from "@/lib/admin/data";
import type { AdminCourse } from "@/lib/admin/types";
import { saveCourseAction } from "./actions";

/** Course details, in a pop-up. Used for "New course" and "Edit details". */
export function CourseForm({
  course,
  categories = [],
  selected = [],
}: {
  course?: AdminCourse;
  categories?: CategoryOption[];
  selected?: string[];
}) {
  return (
    <ModalForm action={saveCourseAction}>
      {course ? <input type="hidden" name="id" value={course.id} /> : null}
      <Field label="Course title" name="title" placeholder="Class 12 Physics Crash Course" defaultValue={course?.title} required />
      <div className="grid grid-cols-2 gap-3">
        <Field label="Class" name="classLevel" type="number" defaultValue={String(course?.classLevel ?? 12)} required />
        <SelectField
          label="Language"
          name="medium"
          defaultValue={course?.medium ?? "Hindi · Hinglish"}
          options={["Hindi · Hinglish", "Hindi", "Hinglish", "English"]}
        />
      </div>
      <div className="grid grid-cols-2 gap-3">
        <Field label="Price (₹)" name="priceInr" type="number" min="0" defaultValue={String(course?.priceInr ?? 249)} required />
        <Field
          label="Price before discount (₹)"
          name="originalPriceInr"
          type="number"
          min="0"
          defaultValue={String(course?.originalPriceInr ?? 0)}
          hint="0 shows no discount"
        />
      </div>
      <div className="grid grid-cols-2 gap-3">
        <Field label="Subjects" name="subjects" placeholder="Physics" defaultValue={course?.subjects.join(", ")} hint="Comma separated" />
        <Field label="Teacher" name="teachers" placeholder="Ajit Sir" defaultValue={course?.teachers.join(", ") ?? "Ajit Sir"} />
      </div>
      <TextAreaField
        label="Short description"
        name="description"
        placeholder="What the course covers, in one or two sentences."
        defaultValue={course?.description}
      />
      <TextAreaField
        label="Highlights"
        name="highlights"
        placeholder={"Recorded class for every chapter\nLive doubt sessions with Ajit Sir"}
        defaultValue={course?.highlights.join("\n")}
        hint="One per line"
        rows={3}
      />
      <label className="block">
        <span className="text-[13px] font-semibold text-coal">Thumbnail image</span>
        <input type="file" name="thumbnail" accept="image/png,image/jpeg,image/webp" className="mt-1.5 block w-full text-sm text-taupe" />
        <span className="mt-1 block text-xs text-taupe">Up to 5 MB. Leave empty to keep the current one.</span>
      </label>
      <SelectField
        label="Thumbnail shape in the app"
        name="thumbnailRatio"
        options={[
          { value: "16:9", label: "Wide — 16:9" },
          { value: "1:1", label: "Square — 1:1" },
          { value: "5:7", label: "Poster (tall) — 5:7" },
        ]}
        defaultValue={course?.thumbnailRatio ?? "16:9"}
        hint="Upload a picture in the same shape so nothing gets cut off."
      />
      {course?.thumbnailUrl ? <CheckboxField label="Remove current thumbnail" name="removeThumbnail" /> : null}
      {categories.length ? (
        <fieldset>
          <input type="hidden" name="categoriesShown" value="1" />
          <legend className="text-[13px] font-semibold text-coal">Show to students in</legend>
          <div className="mt-1.5 flex flex-wrap gap-x-4 gap-y-1.5">
            {categories.map((c) => (
              <label key={c.id} className="flex items-center gap-2 text-sm text-coal">
                <input type="checkbox" name="category" value={c.id} defaultChecked={selected.includes(c.id)} />
                {c.name}
                {c.kind === "track" ? <span className="text-xs text-taupe">track</span> : null}
              </label>
            ))}
          </div>
          <span className="mt-1 block text-xs text-taupe">Students in these classes or tracks see this course first. Manage the list under Categories.</span>
        </fieldset>
      ) : null}
      <CheckboxField
        label={course ? "Published — visible on the website and app" : "Publish now"}
        name="isPublished"
        defaultChecked={course ? course.isPublished : false}
      />
      <ModalActions>{course ? "Save changes" : "Create course"}</ModalActions>
    </ModalForm>
  );
}
