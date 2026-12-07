/**
 * Titik masuk Cloud Functions NOTS. Kontrak: docs/07-api.md.
 *
 * Sprint 1: onUserCreate. Sprint 4: extractTasks (teks), getQuota.
 * S6: foto. S7: suara + purgeExpiredMedia.
 * Berikutnya: deleteAccount & exportData (S8), verifyPurchase (S12).
 */
import { initializeApp } from "firebase-admin/app";

initializeApp();

export { onUserCreate } from "./account/onUserCreate";
export { extractTasks, getQuota } from "./extract/extractTasks";
export { purgeExpiredMedia } from "./media/purgeExpiredMedia";
