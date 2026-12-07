## Ringkasan

<!-- Apa yang berubah dan kenapa. Rujuk ID dari docs/, mis. US-1.1, FR-02, NFR-21. -->

## Cara menguji

<!-- Langkah atau perintah. Sertakan tangkapan layar untuk perubahan UI. -->

## Checklist Definition of Done (docs/12-roadmap-sprint.md §4)

- [ ] Kriteria terima terpenuhi & dicoba di perangkat/emulator
- [ ] Test ditulis; CI hijau
- [ ] Teks UI sesuai microcopy (docs/08-ui-ux.md §4)
- [ ] Event analitik terkait terpasang (docs/11-analitik.md) — bila relevan
- [ ] Tidak ada isi data pengguna di log (NFR-24)
- [ ] Perubahan rules disertai test di `functions/test/rules/`
- [ ] Bila menyentuh prompt/model AI: eval tidak regresi
- [ ] Dokumen di `docs/` diperbarui bila perilaku berubah
