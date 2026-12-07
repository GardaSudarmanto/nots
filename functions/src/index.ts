/**
 * Titik masuk Cloud Functions NOTS. Kontrak: docs/07-api.md.
 *
 * Sprint 1: onUserCreate.
 * Berikutnya: extractTasks (S4), deleteAccount & exportData (S8),
 * purgeExpiredMedia (S7), verifyPurchase (S12).
 */
import { initializeApp } from "firebase-admin/app";

initializeApp();

export { onUserCreate } from "./account/onUserCreate";
