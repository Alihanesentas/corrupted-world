## Aşama 3 — Temel component'ler ve altyapı
Mekaniklerin ve AI'ın üstüne kurulacağı ortak parçalar.

- [x] **3.1** `Events` sinyal otobüsü (bkz. `architecture.md`). **S** · [P] · R: Mimari · Sahip: x
  > Her sinyalin yayan/dinleyeni `events.gd`'de; otobüs mü node sinyali mi kuralı `architecture.md`'de. Sunum: `pres/02-sinyaller-ve-hasar`.
- [x] **3.2** `GameState` iskeleti: state enum, sahne geçiş fonksiyonu (akışı Aşama 8'de doluyor). **S** · R: Core loop · Sahip: x
  > `enum Phase`, `change_state`, `toggle_pause` (sadece PLAYING'den, `pause` action'ı), `change_scene(path, phase)`, `boss_defeated` → VICTORY. Bölge/görev bayrakları 7.1'de (y), `player_died` tepkisi 4.9'da. Test: `tools/tests/test_game_state.gd` (15/15).
- [x] **3.3** `HealthComponent`, `Hitbox`, `Hurtbox`. **M** · [P] · R: Fizik, Mimari · Sahip: x
  > Takım ayrımı layer/mask ile, bir açılışta tek vuruş, i-frame `invulnerable_time`. Test: `tools/tests/test_health_hitbox.gd` (12/12). Sunum: `pres/02-sinyaller-ve-hasar`.
- [x] **3.4** Veri Resource'ları: `EnemyData`, `AttackData`, `SkillData`, `StatBlock`. **S** · R: Mimari · Sahip: x
  > `EnemyData` içinde `StatBlock` var (zorluk = puan), combo `AttackData.next_attack` zinciri, süreler saniye. Test: `tools/tests/test_data_resources.gd` (19/19).
- [x] **3.5** `StateMachine` + `State` temel sınıfı (oyuncu ve AI ortak kullanır). **M** · [P] · R: AI, Mimari · Sahip: x
  > Node tabanlı düz FSM, geçişi state ister (`request`), veri `enter(from, data)` ile, makine önceki state'i hatırlar. `GameState` enum'u `Phase` oldu (isim çakışması). Test: `tools/tests/test_state_machine.gd` (17/17). Sunum: `pres/03-state-machine`.
- [x] **3.6** `Interactable` temeli: Area3D, prompt metni, `interact()`. **S** · R: Fizik · Sahip: y
  > Kararlar (y, 15 Ara): iki dosya. `components/interactable.gd` (`Interactable`, Area3D, nesnenin çocuğu, kendi
  > CollisionShape3D'si menzil; layer 8 `interactable`, mask 2 `player`): `body_entered/exited` ile algılar, autoload yok,
  > project.godot değişmedi. Menzildekiler sınıfın static listesinde; **en yakın** (yatay) olan odak alır, sadece o
  > prompt gösterir ve E'yi `_unhandled_input`'ta alır. **Takedown öncelikli:** `Events.takedown_prompt` açıkken odak yok
  > (sadece dinlenir, Alihan'ın dosyasına dokunulmadı). `enabled` (kapalıyken prompt ve E yok), `one_shot` (ilk kullanımda
  > kendini kapatır). Sinyaller `interacted(actor)`, `focus_changed(focused)`; `interact(actor) -> bool`, `focused()`.
  > Son Interactable ağaçtan çıkınca static durum sıfırlanır (sahne değişimi, menü, restart). Prompt görünümü
  > `components/interact_prompt.gd`'de (6.5). door/switch/terminal'e eklemek 7.1'e kaldı. Deneme:
  > `world/interactables/interactable_test.tscn`. Test: `tools/tests/test_interactable.gd` (47 PASS). Uyarı: bu sahnede
  > 26 (Alihan'ın `controls_list.gd:47` "name" uyarısı ControlsList yüklenince gelir, TakedownPrompt gibi); ControlsList'i
  > kullanan sahnelerde beklenen sayı 26. Sunum: `pres/17-etkilesim`.
- [x] **3.7** `NoiseEmitter`: ses olayı yayar (duyma için). **S** · R: AI · Sahip: y
  > `components/noise_emitter.gd`: `emit_noise(r)` tek seferlik, `start_repeating(r)`/`stop_repeating()` aralıklı; `Events.noise_emitted` yayar, `source` boşsa parent. `debug_draw` yarıçapı halka olarak çizer. Oyuncu yarıçapları (y, 14 Ara): yürüme 2, koşma 5, iniş 6, dodge 4, vuruş 10, kapı 8 m; oyuncuya bağlamak x'te (PR notu). Deneme: walk_test. Test: `tools/tests/test_noise_emitter.gd` (17/17).
- [x] **3.8** Debug araçları: kafa üstü state etiketi, görüş konisi ve duyma yarıçapı çizimi, FPS göstergesi. Tek tuşla aç/kapa. **M** · Sahip: y
  > Demoda AI'ı anlatmanın en kolay yolu bu. AI puanının görünür olmasını sağlar.
  > Kararlar (y, 15 Ara): `debug_ai` action'ı F1; durum küçük autoload `DebugAI`'da (`ai/debug/debug_ai.tscn`, kendi
  > `level_changed` sinyali, `Events`'e ekleme yok); her basış OFF → LABELS (etiket + FPS) → FULL (+ koni/duyma/son ses,
  > alarm halkası, sürü halkası) → OFF; export'ta da çalışır (`allow_in_release`). Etiket: durum, önceki durum, şüphe,
  > Worm'da sürü modu (HP yok); ASCII'de okunsun diye 2D overlay (CanvasLayer), konum `unproject_position`. Bileşen
  > `EnemyDebug` (`ai/debug/enemy_debug.gd`) bug.tscn ve worm.tscn'de; kapalıyken hiçbir şey oluşturmaz, metin sinyalle.
  > `BugStateLabel`/`WormStateLabel` ve test sahnelerinin `show_perception`/`show_alarm`/`show_slots` seçenekleri
  > silindi (F1 yeter). Deneme: bug_test, worm_test. Test: `tools/tests/test_debug_tools.gd` (30/30). Sunum: `pres/15-debug-araclari`.
