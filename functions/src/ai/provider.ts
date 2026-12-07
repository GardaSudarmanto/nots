/**
 * Adaptor penyedia AI (docs/04 §3, keputusan D-02). Pipeline ekstraksi hanya
 * bergantung pada antarmuka ini sehingga penyedia/model bisa diganti tanpa
 * mengubah logika — termasuk saat harga model naik (docs/06 §7).
 */
export interface AiRequest {
  system: string;
  user: string;
  /** JSON Schema untuk structured output. */
  responseSchema: object;
  /** Gambar (foto) atau audio (rekaman suara) untuk model multimodal. */
  media?: { mimeType: string; base64: string };
  /** Data mentah untuk penyedia non-LLM (heuristik); diabaikan LLM. */
  context?: { text: string; localDate: string; mediaKind?: "photo" | "voice" };
}

export interface AiResponse {
  text: string;
  tokensIn: number;
  tokensOut: number;
  /** ID model yang benar-benar menjawab. */
  model: string;
}

export interface AiProvider {
  /** Nama singkat untuk log & laporan, mis. `gemini:gemini-2.5-flash-lite`. */
  readonly id: string;
  generate(req: AiRequest, opts: { timeoutMs: number }): Promise<AiResponse>;
}

/** Penyedia gagal/timeout — klien mendapat `AI_UNAVAILABLE`. */
export class AiUnavailableError extends Error {
  constructor(message: string, options?: { cause?: unknown }) {
    super(message, options);
    this.name = "AiUnavailableError";
  }
}

/** Untuk test: mengembalikan jawaban yang sudah disiapkan secara berurutan. */
export class ScriptedProvider implements AiProvider {
  readonly id = "scripted";
  readonly calls: AiRequest[] = [];

  constructor(private readonly replies: Array<string | Error>) {}

  async generate(req: AiRequest): Promise<AiResponse> {
    this.calls.push(req);
    const next = this.replies.shift();
    if (next === undefined) throw new AiUnavailableError("tidak ada jawaban tersisa");
    if (next instanceof Error) throw next;
    return { text: next, tokensIn: 100, tokensOut: 50, model: "scripted" };
  }
}
