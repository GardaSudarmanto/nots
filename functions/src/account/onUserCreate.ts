import { getFirestore } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import * as functionsV1 from "firebase-functions/v1";

import { REGION } from "../common/config";
import { hashUid } from "../common/log";
import { buildNewUserDoc } from "./userDoc";

/**
 * Membuat `users/{uid}` saat akun Auth baru dibuat (FR-02).
 *
 * Memakai trigger Auth generasi 1 karena v2 hanya menyediakan blocking
 * function (butuh Identity Platform). `create()` gagal bila dokumen sudah ada,
 * sehingga eksekusi ulang (retry) aman / idempoten.
 */
export const onUserCreate = functionsV1
  .region(REGION)
  .auth.user()
  .onCreate(async (user) => {
    const ref = getFirestore().doc(`users/${user.uid}`);
    try {
      await ref.create(buildNewUserDoc(user, new Date()));
      logger.info("user_doc_created", { uid: hashUid(user.uid) });
    } catch (err: unknown) {
      if (isAlreadyExists(err)) {
        logger.info("user_doc_exists", { uid: hashUid(user.uid) });
        return;
      }
      throw err;
    }
  });

function isAlreadyExists(err: unknown): boolean {
  // gRPC status 6 = ALREADY_EXISTS
  return typeof err === "object" && err !== null && (err as { code?: unknown }).code === 6;
}
