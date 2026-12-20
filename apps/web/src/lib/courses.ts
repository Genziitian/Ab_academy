import { SYLLABUS, type SubjectKey } from "@/lib/landing";
export type CourseClass = 9 | 10 | 11 | 12;

export type CurriculumLesson = {
  title: string;
  kind: "lecture" | "practice";
};

export type CurriculumChapter = {
  title: string;
  lessons: CurriculumLesson[];
};

/** Languages every crash course is taught in; the student picks one. */
export const COURSE_LANGUAGES = [
  { value: "Hindi", label: "Hindi", hint: "पूरी पढ़ाई हिंदी में" },
  { value: "Hinglish", label: "Hinglish", hint: "Hindi with English terms" },
] as const;

export type CourseLanguage = (typeof COURSE_LANGUAGES)[number]["value"];

export function isCourseLanguage(value: unknown): value is CourseLanguage {
  return COURSE_LANGUAGES.some((l) => l.value === value);
}

export type Course = {
  id?: string;
  slug: string;
  title: string;
  classLevel: CourseClass;
  board: string;
  subjects: string[];
  /** Short stream label shown on thumbnails, e.g. "Science · PCM + PCB". */
  stream?: string;
  teacher: string;
  teacherTitle?: string;
  teacherBio?: string;
  language: string;
  price: number;
  originalPrice?: number;
  rating: number;
  reviewCount?: number;
  lessons: number;
  chapters?: number;
  questions?: number;
  description: string;
  hindiBlurb?: string;
  highlights: string[];
  deliverables?: { title: string; body: string }[];
  curriculum?: CurriculumChapter[];
  /** Which subject the curriculum preview covers, e.g. "Physics". */
  curriculumSubject?: string;
  batch: string;
  validity?: string;
  tagline?: string;
  badge?: string;
  thumbnailHue: number;
  /** Picture uploaded in the admin panel (a poster for the crash courses). */
  thumbnailUrl?: string;
  /** Its shape: "16:9", "1:1" or "5:7" (tall poster). */
  thumbnailRatio?: string;
  isPublished?: boolean;
  bestseller?: boolean;
};

/** Every crash course runs on the same 35-day study plan (from 25 December). */
export const CRASH_COURSE_DAYS = 35;
/** Lectures promised in every crash course, shown as "20+ lectures". */
export const LECTURES_PLUS = 20;

export const classes = [
  {
    level: 12 as const,
    title: "Class 12",
    tagline: "Class 12 crash courses",
  },
  {
    level: 11 as const,
    title: "Class 11",
    tagline: "Build a strong base for Class 12",
  },
];

export const subjectFilters = [
  "Physics",
  "Chemistry",
  "Mathematics",
  "Biology",
  "Accountancy",
  "Business Studies",
  "Economics",
  "History",
  "Political Science",
  "Geography",
];

export const courseFaqs = [
  {
    q: "What is the medium of teaching?",
    a: "Most batches are bilingual (Hindi + English). Check each course page for the exact medium.",
  },
  {
    q: "Can I download lectures?",
    a: "Recordings stay inside your enrolled classroom. Offline download for selected content will roll out based on licensing.",
  },
  {
    q: "When can I watch the lectures?",
    a: "Anytime. Every lecture is recorded, so you can watch, pause and rewatch at your own pace on the website or the app.",
  },
  {
    q: "Which classes and subjects do you teach?",
    a: "We are launching with Class 12 Physics, Chemistry and Maths. More courses will be added under Akhand Bharat Academy soon.",
  },
  {
    q: "How do refunds work?",
    a: "Refund rules will be published with payments. Until then, contact support before enrolling if you need clarity.",
  },
  {
    q: "Do I get notes and syllabus PDFs?",
    a: "Yes. Enrolled students get premium notes, the most important questions and a subject summary in the course classroom.",
  },
];

const standardDeliverables = (lectures: number, subjects: string) => [
  {
    title: `${lectures}+ recorded lectures`,
    body: `Every chapter of ${subjects}, recorded so you can learn at your own pace.`,
  },
  {
    title: "35-day study plan",
    body: "Classes from 25 December, chapter by chapter, with revision built in.",
  },
  {
    title: "Premium notes",
    body: `Premium notes PDF for every ${subjects} chapter.`,
  },
  {
    title: "Most important questions",
    body: "What is asked most in the exam, chapter by chapter.",
  },
  {
    title: "Subject summary",
    body: `The whole of ${subjects} summed up in a few pages, for the last revision.`,
  },
  {
    title: "Doubt-clearing support",
    body: "Ask a doubt under any lecture and a teacher replies."
  },
];

/** A crash course chapter is one lecture and one practice session. */
function crashCurriculum(subject: SubjectKey): CurriculumChapter[] {
  return SYLLABUS[subject].map((title) => ({
    title,
    lessons: [
      { title: `Lecture — ${title}`, kind: "lecture" },
      { title: `Practice session — ${title}`, kind: "practice" },
    ],
  }));
}

// The three launch courses, matched to the database by slug (see catalog.ts).
// Price, title, description and publishing come from the database; this adds
// the presentation it does not store.
const ajit = {
  teacher: "Ajit Sir",
  teacherTitle: "Physics · Chemistry · Maths",
  teacherBio:
    "One teacher for all three subjects, so concepts connect across Physics, Chemistry and Maths. Ajit Sir records every class himself.",
};

export const courses: Course[] = [
  {
    slug: "class-12-physics-crash-course",
    title: "Class 12 Physics Crash Course",
    classLevel: 12,
    board: "",
    subjects: ["Physics"],
    stream: "Physics",
    ...ajit,
    language: "Hindi · Hinglish",
    price: 149,
    rating: 0,
    lessons: 28,
    batch: "2027 Batch",
    validity: "Until 31 March 2027",
    tagline: "14 chapters · Chapter by chapter",
    thumbnailHue: 20,
    description:
      "Every Class 12 Physics chapter as a recorded class: your last attempt to score 90% in the last 35 days, with important topics, the most important objective and theory questions, and a 35-day master plan.",
    highlights: [
      "Last attempt to score 90% in the last 35 days",
      "Recorded class for every chapter",
      "Important topics",
      "Most important objective questions",
      "Most important theory questions: 2-mark and 5-mark",
      "Master plan for 35 days",
    ],
    deliverables: standardDeliverables(14, "Physics"),
    curriculum: crashCurriculum("Physics"),
    curriculumSubject: "Physics",
  },
  {
    slug: "class-12-chemistry-crash-course",
    title: "Class 12 Physical Chemistry Crash Course",
    classLevel: 12,
    board: "",
    subjects: ["Chemistry"],
    stream: "Chemistry",
    ...ajit,
    language: "Hindi · Hinglish",
    price: 99,
    rating: 0,
    lessons: 6,
    batch: "2027 Batch",
    validity: "Until 31 March 2027",
    tagline: "3 chapters · Chapter by chapter",
    thumbnailHue: 150,
    description:
      "Class 12 Physical Chemistry (Solutions, Electrochemistry, Chemical Kinetics) as recorded classes: your last attempt to score 90% in the last 35 days, with important topics, the most important objective and theory questions, and a 35-day master plan.",
    highlights: [
      "Last attempt to score 90% in the last 35 days",
      "Recorded class for every chapter",
      "Important topics",
      "Most important objective questions",
      "Most important theory questions: 2-mark and 5-mark",
      "Master plan for 35 days",
    ],
    deliverables: standardDeliverables(3, "Physical Chemistry"),
    curriculum: crashCurriculum("Chemistry"),
    curriculumSubject: "Chemistry",
  },
  {
    slug: "class-12-maths-crash-course",
    title: "Class 12 Maths Crash Course",
    classLevel: 12,
    board: "",
    subjects: ["Mathematics"],
    stream: "Maths",
    ...ajit,
    language: "Hindi · Hinglish",
    price: 149,
    rating: 0,
    lessons: 26,
    batch: "2027 Batch",
    validity: "Until 31 March 2027",
    tagline: "13 chapters · Chapter by chapter",
    thumbnailHue: 270,
    description:
      "Every Class 12 Maths chapter as a recorded class: your last attempt to score 90% in the last 35 days, with important topics, the most important objective and theory questions, and a 35-day master plan.",
    highlights: [
      "Last attempt to score 90% in the last 35 days",
      "Recorded class for every chapter",
      "Important topics",
      "Most important objective questions",
      "Most important theory questions: 2-mark and 5-mark",
      "Master plan for 35 days",
    ],
    deliverables: standardDeliverables(13, "Maths"),
    curriculum: crashCurriculum("Maths"),
    curriculumSubject: "Maths",
  },
];

export function getCourse(slug: string) {
  return courses.find((course) => course.slug === slug);
}

export function getCoursesByClass(classLevel?: number) {
  if (!classLevel) return courses;
  return courses.filter((course) => course.classLevel === classLevel);
}

export function formatInr(amount: number) {
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    maximumFractionDigits: 0,
  }).format(amount);
}

export function discountPercent(price: number, original?: number) {
  if (!original || original <= price) return 0;
  return Math.round(((original - price) / original) * 100);
}

/** CSS gradient used for course thumbnails, derived from the course hue. */
// Warm "Saffron & Ink" thumbnail colours. A course's stored hue picks one, so
// each course keeps a stable colour of its own (same mapping as the app).
const THUMBNAIL_PAIRS = [
  ["#e8742a", "#b4521a"], // saffron
  ["#6b7b3a", "#4a5628"], // olive
  ["#1c7c70", "#0f5a50"], // teal
  ["#3a342d", "#1c1814"], // coal
  ["#7a3e8e", "#55286a"], // plum
  ["#c8573a", "#8f3a22"], // terracotta
];

/** Bundled subject art for single-subject PCM courses and the free demo. */
export function courseArt(course: Pick<Course, "subjects" | "price"> & { thumbnailUrl?: string }): string | null {
  if (course.thumbnailUrl) return course.thumbnailUrl;
  if (course.price === 0) return "/images/courses/demo.png";
  if (course.subjects.length !== 1) return null;
  const s = course.subjects[0].toLowerCase();
  if (s === "physics") return "/images/courses/physics.png";
  if (s === "chemistry") return "/images/courses/chemistry.png";
  if (s === "mathematics" || s === "maths") return "/images/courses/maths.png";
  return null;
}

/** True when the course picture is a tall poster that must not be cropped. */
export function hasPoster(course: { thumbnailUrl?: string; thumbnailRatio?: string }): boolean {
  return Boolean(course.thumbnailUrl) && course.thumbnailRatio === "5:7";
}

export function thumbnailGradient(hue: number) {
  const [a, b] = THUMBNAIL_PAIRS[Math.floor((((hue % 360) + 360) % 360) / 60)];
  return `linear-gradient(145deg, ${a}, ${b})`;
}

export function initials(name: string) {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .map((part) => part[0])
    .join("")
    .slice(0, 2)
    .toUpperCase();
}
