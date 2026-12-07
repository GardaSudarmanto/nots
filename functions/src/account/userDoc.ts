import {
  DEFAULT_REMINDER_OFFSETS_MIN,
  DEFAULT_TIMEZONE,
} from "../common/config";

/** Bentuk dokumen `users/{uid}` — docs/05-model-data.md §2. */
export interface UserDoc {
  displayName: string | null;
  email: string | null;
  photoUrl: string | null;
  timezone: string;
  plan: "free" | "pro" | "org";
  planExpiresAt: Date | null;
  defaultReminderOffsets: number[];
  university: string | null;
  consents: {
    privacyVersion: string | null;
    acceptedAt: Date | null;
    aiImprovement: boolean;
  };
  createdAt: Date;
  updatedAt: Date;
}

/** Subset UserRecord yang kita butuhkan — memudahkan test tanpa Admin SDK. */
export interface NewAuthUser {
  uid: string;
  displayName?: string | null;
  email?: string | null;
  photoURL?: string | null;
}

/**
 * Dokumen awal untuk pengguna baru (FR-02). Fungsi murni.
 * Persetujuan privasi dicatat klien saat onboarding, bukan di sini.
 */
export function buildNewUserDoc(user: NewAuthUser, now: Date): UserDoc {
  return {
    displayName: clean(user.displayName, 120),
    email: clean(user.email, 254),
    photoUrl: clean(user.photoURL, 2048),
    timezone: DEFAULT_TIMEZONE,
    plan: "free",
    planExpiresAt: null,
    defaultReminderOffsets: [...DEFAULT_REMINDER_OFFSETS_MIN],
    university: null,
    consents: { privacyVersion: null, acceptedAt: null, aiImprovement: false },
    createdAt: now,
    updatedAt: now,
  };
}

function clean(value: string | null | undefined, max: number): string | null {
  const v = value?.trim();
  return v ? v.slice(0, max) : null;
}
