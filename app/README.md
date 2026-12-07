# NOTS — aplikasi Flutter

Lihat [README utama](../README.md) dan [docs/dev/setup.md](../docs/dev/setup.md).

```
lib/
├── main.dart, main_{dev,staging,prod}.dart   # titik masuk per flavor
├── bootstrap.dart                            # init Firebase, emulator, DI (ProviderScope)
├── app.dart                                  # MaterialApp.router
├── core/   env (flavor, firebase options) · router · theme (design tokens) · utils
├── data/   repository (auth, …) — satu-satunya lapisan yang menyentuh Firebase
├── domain/ entitas murni (AppUser, Task, …)
└── features/  onboarding · reminders · create · settings · shell
```

Flavor Android: `dev` (`id.nots.app.dev`), `staging` (`id.nots.app.staging`), `prod` (`id.nots.app`).
iOS flavors disiapkan menjelang rilis iOS (bulan 7–12).
