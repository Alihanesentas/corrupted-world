## Aşama 11 — Cila, test ve teslim

- [ ] **11.1** Playtest ve denge: zorluk artışı, hasar/can değerleri. **M** · Sahip: x+y
- [ ] **11.2** Bug düzeltme turu. **M** · Sahip: x+y
- [ ] **11.3** Profiler ile performans kontrolü, ekran görüntüsü. **S** · R: Build · Sahip: y
- [x] **11.4** macOS export, konsolda hata kontrolü. **S** · R: Build · Sahip: x
  > 19 Ara 2026 (x/delivery-build): `export_presets.cfg` macOS (universal, ad-hoc imza, test/pres/docs hariç) + Linux duman testi; `tools/release/build_macos.sh` build'i yapar ve paketlenmiş oyunu headless çalıştırıp konsolda hata arar. İlk denemede `AntivirusTerminal` export'ta boss bağlantısını kaybediyordu (SCRIPT ERROR), atalarda VirusBoss arayan yedekle düzeldi. Build 68 MB.
  > Build ad-hoc imzalı: başka bir Mac'te Gatekeeper engeller. README'ye yaz: sağ tık → Aç, ya da `xattr -cr "System of a Down.app"`.
- [ ] **11.5** README: kontroller, 3D track, özellik → rubrik eşlemesi, credit'ler. **S** · Sahip: y
  > 19 Ara 2026 (x, x'in "ne iş varsa" gece talimatıyla): taslak `x/readme`'de: çalıştırma ve Gatekeeper notu, build, isteğe bağlı gerçek Linux, kontroller, 10 rubrik kriteri → sistem ve dosya, öğretici bölümler, testler, credit'ler. y'nin görevi: y bakıp onaylayınca işaretlenir.
- [ ] **11.6** 2-3 dk oynanış videosu: her rubrik kriteri görünsün. **M** · Sahip: x+y
  > 19 Ara 2026 (x): çekim senaryosu `docs/video-script.md` (11 sahne, kriter eşlemesi, hazırlık). Çekim x+y.
- [ ] **11.7** `pres/` son gözden geçirme ve demo provası. Herkes diğerinin sistemini de anlatabilsin. **M** · Sahip: x+y
  > 19 Ara 2026 (x): demo akışı, kim ne anlatır (yedekli), olası sorular ve kontrol listesi `docs/demo-plan.md`. Prova x+y.
