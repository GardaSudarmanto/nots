import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    environment: "node",
    // Test emulator berbagi satu instance emulator — jalankan berurutan.
    fileParallelism: false,
    testTimeout: 20_000,
  },
});
