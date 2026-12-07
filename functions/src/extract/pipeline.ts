/**
 * Pipeline ekstraksi teks: prompt → model → validasi (retry 1x) →
 * pasca-pemrosesan. Tidak menyentuh Firestore (lihat extractTasks.ts),
 * sehingga dipakai juga oleh runner eval.
 */
import type { AiProvider } from "../ai/provider";
import { localNow, WEEKDAYS_ID } from "./dates";
import { postprocess } from "./postprocess";
import { buildUserPromptV1, PROMPT_VERSION, SYSTEM_PROMPT_V1 } from "./prompts/v1";
import { modelOutputSchema, modelResponseJsonSchema, type Proposal } from "./schema";

/** Batas waktu satu panggilan model (docs/07). */
export const MODEL_TIMEOUT_MS = 20_000;

/** JSON invalid setelah retry → `AI_BAD_OUTPUT`. */
export class AiBadOutputError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AiBadOutputError";
  }
}

export interface ExtractInput {
  captureId: string;
  text: string;
  /** ISO dengan offset, dari perangkat. */
  clientNow: string;
  timezone: string;
}

export interface ExtractResult {
  proposals: Proposal[];
  model: string;
  promptVersion: string;
  tokensIn: number;
  tokensOut: number;
  latencyMs: number;
  attempts: number;
}

function parseModelJson(raw: string) {
  let json: unknown;
  try {
    // Beberapa model membungkus JSON dengan ```json … ```.
    json = JSON.parse(raw.replace(/^\s*```(?:json)?\s*|\s*```\s*$/g, ""));
  } catch (err) {
    return { ok: false as const, error: `JSON tidak valid: ${(err as Error).message}` };
  }
  const parsed = modelOutputSchema.safeParse(json);
  if (!parsed.success) {
    return { ok: false as const, error: parsed.error.issues.slice(0, 5).map((i) => `${i.path.join(".")}: ${i.message}`).join("; ") };
  }
  return { ok: true as const, data: parsed.data };
}

export async function runTextExtraction(
  provider: AiProvider,
  input: ExtractInput,
  opts: { timeoutMs?: number; clock?: () => number } = {},
): Promise<ExtractResult> {
  const clock = opts.clock ?? Date.now;
  const started = clock();
  const now = new Date(input.clientNow);
  const local = localNow(now, input.timezone);
  const userPrompt = buildUserPromptV1(
    {
      clientNow: input.clientNow,
      weekdayToday: WEEKDAYS_ID[local.weekday]!,
      localDate: local.date,
      timezone: input.timezone,
    },
    input.text,
  );

  let tokensIn = 0;
  let tokensOut = 0;
  let model = provider.id;
  let user = userPrompt;
  let lastError = "";

  for (let attempt = 1; attempt <= 2; attempt++) {
    const res = await provider.generate(
      {
        system: SYSTEM_PROMPT_V1,
        user,
        responseSchema: modelResponseJsonSchema,
        context: { text: input.text, localDate: local.date },
      },
      { timeoutMs: opts.timeoutMs ?? MODEL_TIMEOUT_MS },
    );
    tokensIn += res.tokensIn;
    tokensOut += res.tokensOut;
    model = res.model;

    const parsed = parseModelJson(res.text);
    if (parsed.ok) {
      return {
        proposals: postprocess(parsed.data.tasks, {
          captureId: input.captureId,
          now,
          localDate: local.date,
          timezone: input.timezone,
        }),
        model,
        promptVersion: PROMPT_VERSION,
        tokensIn,
        tokensOut,
        latencyMs: clock() - started,
        attempts: attempt,
      };
    }
    lastError = parsed.error;
    // docs/06 §4 langkah 1: minta model memperbaiki keluarannya sekali.
    user = `${userPrompt}\n\nJawaban sebelumnya tidak sesuai skema (${lastError}). Perbaiki dan keluarkan HANYA JSON yang valid.`;
  }
  throw new AiBadOutputError(lastError);
}
