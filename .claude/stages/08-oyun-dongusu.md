## Aşama 8 — Oyun döngüsü ve UI

- [ ] **8.1** `GameState` akışı: Ana menü → Intro → Oyun ↔ Pause → Game over/Restart → Victory. **M** · [P] · R: Core loop · Sahip: x
- [ ] **8.2** HUD: can, XP, skill cooldown'ları. Sadece sinyalle güncellenir. **M** · R: UI · Sahip: x
  > **16 Ara gece (Claude, x yokken; branch `x/hud`, #46'nın üstünde):** Yapıldı (cooldown'lar hariç: skill sistemi 7.3'te
  > yok). Terminal görünümü: sol üstte `INTEGRITY [####....] 56/100` (%30 altı kırmızı, vurulunca parlar), XP barı
  > (progression `xp_changed` yayınca görünür), ortada kısa mesajlar ("> checkpoint synced", level up, bölge tamiri, yeni
  > skill), ölünce "PROCESS TERMINATED / core dumped. restoring from last checkpoint..." ekranı. Hepsi sinyalle, her karede
  > hiçbir şey okunmaz. Envanterdeki tema `ui/theme/terminal_theme.tres`'e taşındı (ortak). Yeni sinyal
  > `player_health_changed` (açılışta da gelir, HUD canı ilk karede bilsin diye). Deneme: `player_test.tscn`.
  > Test: `test_hud.gd` (19 kontrol). **x'e sorulacak:** metinler (Türkçe mi İngilizce mi, "INTEGRITY" adı), konum,
  > boyut. **Açık:** skill cooldown'ları 7.3 gelince; HUD'un ASCII glif barları yerine görsel bar istenirse kolay değişir.
- [ ] **8.3** Menüler: ana menü, pause, ayarlar (ses), game over, victory. Klavye/gamepad ile gezinme. **M** · R: UI, Ses · Sahip: x
- [ ] **8.4** Kontroller ekranı. **S** · R: Kontrol · Sahip: x
