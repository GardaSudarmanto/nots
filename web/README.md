# Situs NOTS (US-W.1, US-W.2)

Situs statis tanpa build step di `public/` — HTML + satu CSS + satu JS kecil,
tanpa font eksternal/framework → LCP ≤ 2,5 dtk mudah tercapai di 4G.
(Rencana awal Astro tidak dipakai: 5 halaman tidak butuh generator.)

| Halaman | Isi |
|---------|-----|
| `/` | Landing (BP Tabel 34: Hero, Masalah, Cara kerja, Fitur, Harga, FAQ, CTA); schema `SoftwareApplication` + `FAQPage` |
| `/privasi` | Kebijakan Privasi (dari docs/10 §1) — **draf**, perlu tinjauan hukum |
| `/syarat` | Syarat & Ketentuan — **draf** |
| `/hapus-akun` | Cara hapus akun dari app & tanpa app (syarat Google Play) |

Isian `[ … ]` (nama badan usaha, alamat, email kontak, usia minimum) wajib
dilengkapi sebelum closed testing. Versi kebijakan (`2026-12`) harus sama dengan
`kPrivacyVersion` (app) & `PRIVACY_POLICY_VERSION` (functions); menaikkannya
membuat app meminta persetujuan ulang.

Analitik: isi `GA_ID` di `public/site.js` (event `click_download`,
`view_pricing`, `faq_open`). Kosong = tidak ada skrip pihak ketiga.

## Coba lokal & deploy

```bash
firebase emulators:start --only hosting --project demo-nots   # http://localhost:5000
firebase deploy --only hosting --project <project-prod>
```

App menautkan ke `https://<projectId>.web.app/privasi` sampai domain dibeli;
setelah itu build app dengan `--dart-define=SITE_URL=https://domain-nots`.
