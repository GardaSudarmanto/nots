import { GoogleGenAI } from "@google/genai";

import { type AiProvider, type AiRequest, type AiResponse, AiUnavailableError } from "./provider";

export interface GeminiOptions {
  model: string;
  /** Gemini Developer API (dipakai runner eval lokal). */
  apiKey?: string;
  /** Vertex AI (produksi, kredensial akun layanan — D-02). */
  project?: string;
  location?: string;
}

/**
 * Gemini lewat SDK `@google/genai`. Produksi memakai Vertex AI (data tidak
 * dipakai melatih model — docs/06 §8); runner eval boleh memakai API key.
 */
export class GeminiProvider implements AiProvider {
  readonly id: string;
  private readonly client: GoogleGenAI;

  constructor(private readonly opts: GeminiOptions) {
    this.id = `gemini:${opts.model}`;
    this.client = opts.apiKey
      ? new GoogleGenAI({ apiKey: opts.apiKey })
      : new GoogleGenAI({ vertexai: true, project: opts.project, location: opts.location });
  }

  async generate(req: AiRequest, { timeoutMs }: { timeoutMs: number }): Promise<AiResponse> {
    try {
      const res = await this.client.models.generateContent({
        model: this.opts.model,
        contents: req.media
          ? [
              {
                role: "user",
                parts: [{ inlineData: { mimeType: req.media.mimeType, data: req.media.base64 } }, { text: req.user }],
              },
            ]
          : req.user,
        config: {
          systemInstruction: req.system,
          temperature: 0,
          responseMimeType: "application/json",
          responseJsonSchema: req.responseSchema,
          httpOptions: { timeout: timeoutMs },
        },
      });
      return {
        text: res.text ?? "",
        tokensIn: res.usageMetadata?.promptTokenCount ?? 0,
        tokensOut: res.usageMetadata?.candidatesTokenCount ?? 0,
        model: res.modelVersion ?? this.opts.model,
      };
    } catch (err) {
      throw new AiUnavailableError(`Gemini gagal: ${(err as Error).message}`, { cause: err });
    }
  }
}
