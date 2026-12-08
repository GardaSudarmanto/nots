/**
 * Titik masuk Cloud Functions NOTS. Kontrak: docs/07-api.md.
 *
 * Sprint 1: onUserCreate. Sprint 4: extractTasks (teks), getQuota.
 * S6: foto. S7: suara + purgeExpiredMedia. S8: deleteAccount, exportData.
 * Berikutnya: verifyPurchase (S12).
 */
import { initializeApp } from "firebase-admin/app";

initializeApp();

export { deleteAccount } from "./account/deleteAccount";
export { exportData } from "./account/exportData";
export { onUserCreate } from "./account/onUserCreate";
export { extractTasks, getQuota } from "./extract/extractTasks";
export { purgeExpiredMedia } from "./media/purgeExpiredMedia";
