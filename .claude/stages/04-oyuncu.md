## Aşama 4 — Oyuncu mekanikleri

- [x] **4.1** Oyuncu kontrolcüsü (hafif figür): `CharacterBody3D`, ivmelenme/yavaşlama, zıplama, eğim, coyote time. **M** · [P] · R: Kontrol · Sahip: x
  > Kararlar (x, 11 Ara): state'ler Idle/Move/Jump/Fall (`player/states/`, `PlayerState` temeli), çevik his (0,1 s ivme, 0,08 s durma, havada %60), hareket yönüne bakar (saldırıda mouse'a dönme 4.5), değişken zıplama (`jump_cut` 0,45). `player/player.tscn` (layer 2, Hurtbox mask 6, HealthComponent i-frame 0,5 s). Test: `tools/tests/test_player_controller.gd` (13/13). Haritada dene: `player/player_test.tscn` (4.2'ye kadar y'nin `walk_camera.gd`'si). Sunum: `pres/04-oyuncu-kontrolcusu`.
- [x] **4.2** Kamera rig: yüksek, izometriğe yakın takip kamerası (≈50°, dar FOV), yumuşak takip, scroll zoom (2.3'e bağlanır), oyuncunun önündeki duvarları saydamlaştırma. Mouse ile nişan noktası (zemine ray). Ölçüler `level-metrics.md`. **M** · [P] · R: Kontrol · Sahip: x
  > Kararlar (x, 11 Ara): zoom uzaklık 9-18 m (FOV 30° sabit), yaw sabit, fareye kayma (%25, en fazla 2 m), duvarda oyuncu etrafında delik. `camera/camera_rig.tscn`: `aim_point` (4.5 bunu okur), `zoom_changed(distance)` (2.3 bunu dinler). Delik: `rendering/cutout/world_cutout.gdshader` + `project.godot` `[shader_globals]`; y'nin `prop_body` ve `trim_dim` materyalleri aynı renklerle bu shader'a çevrildi (zemin değişmedi). Test: `tools/tests/test_camera_rig.gd` (10/10). Sunum: `pres/05-kamera`.
- [ ] **4.3** Oyuncu animasyonu: `AnimationTree`, idle/walk/run blend + aksiyon state'leri. **M** · R: Görsel · Sahip: x
- [x] **4.4** Dodge: i-frame, cooldown. **S** · R: Kontrol · Sahip: x
  > **Bitti (11 Ara 2026):** `player/states/dodge.gd`. Kararlar (x): WASD yönü, yoksa ileri; sadece yerde; 4 m / 0,35 sn; i-frame ilk 0,25 sn (`HealthComponent.make_invulnerable`); cooldown 0,6 sn; tuş tamponu 0,1 sn. Test: `tools/tests/test_player_dodge.gd`.
- [ ] **4.5** Dövüş: veri kablosu ve yazılım araçlarıyla combo'lar (hafif 3 vuruş, ağır saldırı), mouse yönüne saldırı, kablonun prosedürel çizimi ve fiziği (kendi kodumuz), input buffer, hitbox açık pencereleri (`AttackData`). Araç seti tasarım kararı (insana sorulur). **L** · [P] · R: Kontrol, Görsel · Sahip: x
- [ ] **4.6** Repair strike: düşmana ekstra hasar, terminali tamir eder. **S** · Sahip: x
- [ ] **4.7** Game feel: hitstop, kamera sarsıntısı, knockback. **M** · R: Görsel · Sahip: x
- [ ] **4.8** Etkileşim: `interact` ile terminal/NPC, `RigidBody3D` kutuları itme. **S** · R: Fizik · Sahip: x
- [ ] **4.9** Ölüm, checkpoint ve respawn. **S** · R: Core loop · Sahip: x
  > Karar (x, 11 Ara 2026): oyuncu ölünce game over yok, son checkpoint'ten ya da son kayıt (save) noktasından devam eder. `GameState` `Events.player_died`'ı burada dinler.
- [ ] **4.10** Oyuncu sesleri: adım, kablo, dodge, hasar. **S** · R: Ses · Sahip: x
