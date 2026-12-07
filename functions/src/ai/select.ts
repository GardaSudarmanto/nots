import { GeminiProvider } from "./gemini";
import { HeuristicProvider } from "./heuristic";
import type { AiProvider } from "./provider";

/**
 * Model default (D-02: kelas Flash-Lite via Vertex AI). Ganti lewat env
 * `AI_MODEL` di `functions/.env.<project>` — tanpa ubah kode.
 * Verifikasi ketersediaan & harga model sebelum deploy.
 */
export const DEFAULT_MODEL = "gemini-2.5-flash-lite";
/** Region Vertex AI terdekat yang menyediakan model Gemini. */
export const DEFAULT_VERTEX_LOCATION = "asia-southeast1";

let cached: AiProvider | undefined;

/**
 * Memilih penyedia dari env:
 * - `AI_PROVIDER=heuristic` (default di emulator): tanpa AI, untuk demo/test.
 * - `AI_PROVIDER=gemini` (default produksi): Vertex AI dengan kredensial
 *   akun layanan Functions.
 */
export function aiProvider(): AiProvider {
  if (cached) return cached;
  const env = process.env;
  const kind = env.AI_PROVIDER ?? (env.FUNCTIONS_EMULATOR === "true" ? "heuristic" : "gemini");
  cached =
    kind === "heuristic"
      ? new HeuristicProvider()
      : new GeminiProvider({
          model: env.AI_MODEL ?? DEFAULT_MODEL,
          apiKey: env.GEMINI_API_KEY,
          project: env.GCLOUD_PROJECT ?? env.GOOGLE_CLOUD_PROJECT,
          location: env.VERTEX_LOCATION ?? DEFAULT_VERTEX_LOCATION,
        });
  return cached;
}
