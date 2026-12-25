## Aşama 8 — Oyun döngüsü ve UI

- [ ] **8.1** `GameState` akışı: Ana menü → Intro → Oyun ↔ Pause → Game over/Restart → Victory. **M** · [P] · R: Core loop · Sahip: x
  > **16 Ara gece (Claude, x yokken; branch `x/menus`, #47'nin üstünde):** Yapıldı. `GameState`: `start_game` (intro dosyası
  > `intro/intro.tscn` varsa INTRO, yoksa oyun), `finish_intro` (y'nin intro'su bitince çağırır), `restart_game`,
  > `go_to_menu`, `quit_game`. Game over yok (4.9 kararı), "restart" oyunu baştan açar. Oyun sahnesi `game/game.tscn`
  > (y'nin dünyası + oyuncu, kamera, ASCII açık, HUD, envanter, pause, zafer; oyuncu `PlayerStart` marker'ında).
  > **Ana sahne artık `ui/menus/main_menu.tscn`** (eskiden `world/world_test.tscn`; y F6 ile kendi sahnelerini açar).
  > Test: `test_menus.gd` (20 kontrol). Sunum: `pres/12-oyun-akisi` (artifact linki README'de). x test edince kutu işaretlenir.
- [ ] **8.2** HUD: can, XP, skill cooldown'ları. Sadece sinyalle güncellenir. **M** · R: UI · Sahip: x
  > **16 Ara gece (Claude, x yokken; branch `x/hud`, #46'nın üstünde):** Yapıldı (cooldown'lar hariç: skill sistemi 7.3'te
  > yok). Terminal görünümü: sol üstte `INTEGRITY [####....] 56/100` (%30 altı kırmızı, vurulunca parlar), XP barı
  > (progression `xp_changed` yayınca görünür), ortada kısa mesajlar ("> checkpoint synced", level up, bölge tamiri, yeni
  > skill), ölünce "PROCESS TERMINATED / core dumped. restoring from last checkpoint..." ekranı. Hepsi sinyalle, her karede
  > hiçbir şey okunmaz. Envanterdeki tema `ui/theme/terminal_theme.tres`'e taşındı (ortak). Yeni sinyal
  > `player_health_changed` (açılışta da gelir, HUD canı ilk karede bilsin diye). Deneme: `player_test.tscn`.
  > Test: `test_hud.gd` (19 kontrol). **x'e sorulacak:** metinler (Türkçe mi İngilizce mi, "INTEGRITY" adı), konum,
  > boyut. **Açık:** ~~skill cooldown'ları 7.3 gelince~~ (x 17 Ara, `x/skills-4-5`: alt ortada 5 slotlu `SkillBar`); HUD'un ASCII glif barları yerine görsel bar istenirse kolay değişir.
- [ ] **8.3** Menüler: ana menü, pause, ayarlar (ses), game over, victory. Klavye/gamepad ile gezinme. **M** · R: UI, Ses · Sahip: x
  > **16 Ara gece (Claude, `x/menus`):** Ana menü (new process / controls / volume / exit), pause (resume / controls / volume /
  > restart / main menu / exit; Esc), zafer ekranı ("SYSTEM RESTORED", `boss_defeated` ile). Terminal teması ortak.
  > Ses: Master bus kaydırıcısı (`VolumeSlider`; kaydedilmiyor). Klavye/gamepad: Godot focus (panel açılınca ilk buton seçili).
  > Game over ekranı yok (karar). **x'e sorulacak:** metinler/başlık (şimdilik proje adı), ayarların kaydedilmesi.
  > **Karar (x, 18 Ara 2026), hepsi a:** intro y'nin (9.2), dokunulmadı; game over yok kalır; ses + tam ekran kaydedilir,
  > tam ekran ayarı eklenir; victory'de süre ve ölüm sayısı, 12.17 "öğrenilenler" için boş blok.
  > **18 Ara (Claude, branch `x/game-loop-polish`):** `Settings` autoload (`user://settings.cfg`), `VolumeSlider` onun
  > üstünden kaydeder, ana menü ve pause'a `fullscreen` (`FullscreenToggle`). Victory: `%Stats` ("uptime 12:34 / crashes 3",
  > `GameState.play_seconds`/`deaths`), `%Learned` bloğu gizli, 12.17 `VictoryScreen.set_learned(lines)` ile doldurur.
  > Test: `test_game_loop_polish.gd` (35 kontrol).
  > **25 Ara 2026 (x onayladı, y yaptı, branch `y/lives-game-over`):** `GameOverScreen` (`ui/menus/`): son checkpoint'ten
  > devam (3 hak geri gelir) / restart / main menu. HUD'da `LivesLabel`. Kalan hak kayda yazılır. Test: `test_lives.gd`.
- [ ] **8.4** Kontroller ekranı. **S** · R: Kontrol · Sahip: x
  > **16 Ara gece (Claude, `x/menus`):** `ControlsList` menü ve pause'da: satırlar Input Map'ten okunur (tuş değişince ekran
  > kendiliğinden doğru). Gamepad tuşları henüz listelenmiyor (map'te gamepad yok).
  > **18 Ara (x kararı a, `x/game-loop-polish`):** başlık satırı + klavye ve gamepad sütunları yan yana (`pad_keys`, Xbox
  > adları; tek çubuğun 4 yönü "L stick"). "skills / stats" (Tab) satırı eklendi. Prompt'lar yine sadece klavye
  > (`action_keys`).
- [ ] **8.5** Harita ekranı: M ile açılan tam ekran ASCII harita, minimap yok. **S** · R: UI, Level · Sahip: x
  > **Karar (x, 17 Ara 2026):** önerilen 7 seçeneğin hepsi a. Görünüm yürüme haritasından (navmesh) otomatik çizilen,
  > bölge renkli ASCII ızgara (dünya değişince kendiliğinden güncel). Gösterilen: oyuncu konumu ve yönü, mevcut hedef,
  > bölge adları ve tamir durumu, terminaller. Fog of war yok, harita baştan açık. Açıkken oyun durur. Zoom/pan yok,
  > bütün level tek ekran. M aç/kapa, Esc kapatır; pause menüsü veya envanter açıkken açılmaz. Sunum yok.
  > **17 Ara (Claude, branch `x/map-screen`):** Yapıldı. `ui/map/map_grid.gd` (`MapGrid`), `ui/map/map_screen.tscn/.gd`
  > (`MapScreen`), `open_map` (M), Kontroller ekranına "map" satırı. Test: `test_map_screen.gd` (21 kontrol).
  > **x'e sorulacak:** Godot'da görünüm (renkler, yazı boyutu, glifler). x test edince kutu işaretlenir.
