/**
 * Kontrak data ekstraksi: keluaran model (docs/06 §1), request & response
 * callable `extractTasks` (docs/07).
 */
import { z } from "zod";

const confidence = z.preprocess(
  (v) => (typeof v === "number" ? Math.min(1, Math.max(0, v)) : v),
  z.number(),
);

const nullableString = z.preprocess(
  (v) => (typeof v === "string" && v.trim() === "" ? null : v),
  z.string().nullable(),
);

/** Satu tugas mentah dari model. Longgar pada hal kecil, ketat pada format. */
export const modelTaskSchema = z.object({
  title: nullableString,
  course: nullableString,
  dueDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable(),
  dueTime: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/).nullable(),
  dateExpression: nullableString.optional().default(null),
  confidence: z.object({
    title: confidence,
    course: confidence,
    date: confidence,
    time: confidence,
  }),
  sourceSpan: nullableString.optional().default(null),
});

export const modelOutputSchema = z.object({
  transcript: nullableString.optional().default(null),
  ocrText: nullableString.optional().default(null),
  tasks: z.array(modelTaskSchema),
});

export type ModelTask = z.infer<typeof modelTaskSchema>;
export type ModelOutput = z.infer<typeof modelOutputSchema>;

/**
 * JSON Schema untuk *structured output* model. Ditulis tangan (bukan
 * dihasilkan dari zod) agar tetap dalam subset yang didukung penyedia.
 */
export const modelResponseJsonSchema = {
  type: "object",
  properties: {
    transcript: { type: ["string", "null"] },
    ocrText: { type: ["string", "null"] },
    tasks: {
      type: "array",
      items: {
        type: "object",
        properties: {
          title: { type: ["string", "null"] },
          course: { type: ["string", "null"] },
          dueDate: { type: ["string", "null"], description: "YYYY-MM-DD" },
          dueTime: { type: ["string", "null"], description: "HH:mm 24 jam" },
          dateExpression: { type: ["string", "null"] },
          confidence: {
            type: "object",
            properties: {
              title: { type: "number" },
              course: { type: "number" },
              date: { type: "number" },
              time: { type: "number" },
            },
            required: ["title", "course", "date", "time"],
          },
          sourceSpan: { type: ["string", "null"] },
        },
        required: ["title", "course", "dueDate", "dueTime", "dateExpression", "confidence", "sourceSpan"],
      },
    },
  },
  required: ["tasks"],
} as const;

export const REVIEW_REASONS = [
  "tanggal_ambigu",
  "jam_tidak_disebut",
  "tanggal_lewat",
  "keyakinan_rendah",
  "field_kosong",
] as const;
export type ReviewReason = (typeof REVIEW_REASONS)[number];

export interface Proposal {
  id: string;
  title: string | null;
  course: string | null;
  /** ISO UTC. */
  dueAt: string | null;
  allDay: boolean;
  confidence: { title: number; course: number; date: number; time: number };
  needsReview: boolean;
  reviewReasons: ReviewReason[];
  sourceSpan: string | null;
}

export const TEXT_MIN = 3;
export const TEXT_MAX = 5000;

/** Request `extractTasks` (docs/07). Validasi bentuk; aturan bisnis di handler. */
export const extractRequestSchema = z.object({
  captureId: z.uuid(),
  type: z.enum(["text", "voice", "photo"]),
  origin: z.enum(["in_app", "share"]),
  text: z.string().optional(),
  storagePath: z.string().max(512).optional(),
  clientNow: z.iso.datetime({ offset: true }),
  timezone: z.string().min(1).max(64),
  promptVersion: z.string().max(16).optional(),
  /** Teks OCR perangkat (pratinjau ML Kit) untuk foto — opsional. */
  ocrHint: z.string().max(10_000).optional(),
});

export type ExtractRequest = z.infer<typeof extractRequestSchema>;

export interface ExtractResponse {
  captureId: string;
  sourceText: string;
  proposals: Proposal[];
  quota: { used: number; limit: number; resetsAt: string };
}
