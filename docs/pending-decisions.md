# Bekleyen kararlar (x için, 16 Ara 2026 gece yazıldı)

Gece x yokken yapılan işlerde varsayılan değerler kullanıldı; aşağıdakiler **x'in kararı**.
Her maddede önerim **kalın**. Karar verilince ilgili aşama dosyasına "Karar (x, tarih)" olarak
işlenir ve bu dosyadan satır silinir.

## A. AI tasarımı (rubrik: "AI mantığı öğrencinin kendi işi", kodu yazmadan önce x seçer)
Şu an açık AI kararı yok (6.2 Helper ve 9.3 Virus boss kararları aşama dosyalarında).

## A2. Öğretici tasarım (17 Ara 2026)
Kararlar verildi: `.claude/stages/12-ogretici.md` (her CS konusu ayrı bölüm, diğerleri önerilen).
Açık kalan sadece y ile konuşulacaklar (D bölümü).

## B. Gece yapılan işlerdeki varsayılanlar (oyunda deneyip söyle)
| İş | Değer | Nerede değişir |
|---|---|---|
| 4.7 hitstop | normal 0,05 sn, ağır 0,08, bitiriş 0,06; öldüren ×1,8 | `AttackData` Feel grubu, `GameTime` |
| 4.7 sarsıntı | 0,2 / 0,35 / 0,3, oyuncu vurulunca ×1,8; ASCII glifleri sarsıntıda kayıyor, rahatsız mı? | `AttackData`, `CameraRig` Shake |
| 4.7 oyuncu itilmesi | ~0,5 m | `Player` Knockback |
| 4.9 respawn | 2,5 sn bekleme, 1,5 sn dokunulmazlık; checkpoint can doldurmuyor; düşmanlar sıfırlanmıyor; ceza yok | `GameState.RESPAWN_DELAY`, `PlayerLife`, `Checkpoint.heal_on_touch` |
| 4.13 kill cam | 16 Ara x: sadece kalabalıkta (8 m'de 3+ düşman) %35 şansla, 0,5 sn %30 hız, 6 sn bekleme, zoom yok | `Player/KillCam` |
| 2.5 kan | Bug açık kırmızı, Worm mercan ×1,25, Virus pembe-kırmızı ×1,5; vuruş 3,2 / öldürme 7 / patlama 6. Fazla mı, ASCII altında açık kırmızı okunuyor mu? | `combat/vfx/blood/palettes.tres`, `Game/CombatChaos` |
| 8.2 HUD | İngilizce terminal metinleri ("INTEGRITY", "PROCESS TERMINATED") — Türkçe mi? | `ui/hud/hud.tscn` |
| 8.3 menü | başlık şimdilik proje adı; ses ayarı kaydedilmiyor | `ui/menus/main_menu.tscn` |
| 4.8 kutu | 20 kg blok 2,5 m/s, 200 kg 0,5 m/s | `Player/PropPusher` |
| 6.2 Assist (16 Ara, x AFK) | hedef 5 sn hatırlanır, menzil 14 m, nişan 0,4 sn, mermi 16 m/s, 2 sn ömür, hafif yönelme (3 rad/sn) | `Helper/AssistTracker`, `StateMachine/Assist`, `lag_bolt.tscn` |
| 6.2 Guide (16 Ara, x AFK) | oyuncu 4 sn durursa başlar; oyuncu 6 m geride kalınca bekler, 3,5 m'ye gelince devam; 15 m'de bırakır; hedefe 6 m kala biter; etiket "> MEMORY" | `StateMachine/Follow` `guide_after`, `StateMachine/Guide` |
| 6.3 Guide (17 Ara) | selam yarıçapı 6 m, uzaklaşınca 15 m'de biter; selam 2,5 sn, adım sonrası "[ OK ]" 0,8 sn, kapanış 4 sn; el sallama klibi `Interact` | `Guide`, `TutorialRunner`, `default_tutorial.tres` |
| 6.3 hedef oku | amber renk, kenar payı 48 px, hedefin 2,6 m üstünde `v`, mesafe metre olarak | `Hud/Root/ObjectiveIndicator` |
| 1.8 ışık | ortam 0,18; güneş 0,35 soğuk mavi; bölge ışığı 28 m, 12 m yukarıda, bozuk 0,7 / sakin 0,9, titreme %45, geçiş 2 sn; ışık sütunu 30 m, nabız %35. ASCII altında çok karanlık mı? | `world/lighting/` Inspector |

## C. Performans (2.7)
- M1'de 1080p'de ASCII açık Forward+ **48 fps**, Mobile renderer **81 fps** (ayrıntı: `.claude/stages/02-shader.md` 2.7).
  Öneri: **Mobile'a geç** (`project.godot` → Rendering → Renderer), görüntüyü bir kez karşılaştır.
  Denemek için: `"$GODOT" --path . --rendering-method mobile` (proje ayarı değişmeden).

## D. y ile konuşulacak
- **Vuruş efekti Bug/Worm'da yok (2.5):** `HitEffects` (`combat/vfx/hit_effects.gd`: her vuruşta veri kanı + kıvılcım,
  öldüren vuruşta daha büyüğü) şu an sadece `training_dummy.tscn`'de. Bug/Worm sahnesine çocuk node olarak eklenir:
  `hurtbox` = Hurtbox, `health` = HealthComponent, `height_offset` ~0. Sahneler y'nin; y ekler ya da x'e izin verir.
- **Helper'ın yeri (6.2):** `npcs/helper/helper.tscn` Memory'de Bug'ların arasına instance edilir, Inspector'da
  `starts_trapped` açılır (yanındaki 12 m içindeki düşmanlar ölünce "[E] Free" açılır). Memory y'nin sahnesi.
- **Guide hedefleri (6.2):** `GuideWaypoint` (`npcs/helper/guide_waypoint.gd`, `Marker3D`) her bölgenin hedef noktasına
  konmalı (`region_id` = memory/network/storage/core). Bölge sahneleri y'nin; yerleri y seçsin ya da x'e izin versin.
  Bölge tamiri `Events.region_repaired(region_id)` ile kapanıyor; 7.1 görev bayrakları gelince oraya bağlanır.
- y'nin `bug_test`/`worm_test` sahneleri ölümde canı kendileri dolduruyor; artık gerek yok (`PlayerLife` yapıyor). Kalsa da
  bozmuyor (oyuncu olduğu yerde kalkıyor).
- `test_navigation` bir kontrolde kırık ("path goes to the asked target", 18 m sapma), gece değişikliklerinden önce de kırıktı.
- Ana sahne artık ana menü; y kendi sahnelerini F6 ile açar.
- Checkpoint'lerin haritadaki yerleri (y'nin bölgeleri): `world/interactables/checkpoint/checkpoint.tscn` instance edilir.
- 4.8 `interact` için 3.6 `Interactable` bekleniyor.
- **Takedown (4.14) Bug/Worm'a bağlanacak (y'nin sahneleri, y'nin onayı lazım):** düşman sahnesine `TakedownTarget`
  (`combat/takedown/takedown_target.gd`) çocuk olarak eklenir, göğüs hizasına konur; `health` = HealthComponent,
  `freeze_nodes` = StateMachine (+ varsa AnimationPlayer/EnemyNavigation), `visual` = model, `body_size`/`body_color`
  düşmana göre. Düşmanın ölüm mantığı `died` sinyalinde çalışmaya devam eder (takedown `health.kill()` ile öldürür).
  Kod tarafında y'nin dosyalarına başka değişiklik gerekmez.
- **Storage giydirmesi (1.7, x):** kule (`Dress/ArchiveSpire`, vault'un kuzeybatı köşesi) yeni çarpışma ekledi; kayıtlı
  `world_navmesh.res` bir sonraki bake'te onu içerir (labirent rafları eski duvar iziyle aynı, değişiklik yok).
  `test_navmesh.gd` `world.tscn`'i `preload` ettiği için kulenin script'i (`Events`'e bağlanıyor) derleme anında
  "Identifier not found: Events" yazıyor; kontroller yine geçiyor (58/58). architecture.md kuralı: `_run` içinde `load()`.
- **Antivirus imzası bayrağı (7.1, y → 9.3, x):** Core arenasındaki `AntivirusTerminal` bayrağı tek yerden okur:
  `RegionState.has_signature() -> bool` (yoksa false). 7.1'de Geri Dönüşüm Kutusu ödülü bu metodu `RegionState`'e eklerse
  terminal kendiliğinden çalışır; başka değişiklik gerekmez. O zamana kadar sadece Inspector'daki `debug_has_signature`.
- **Core arenası (9.4, x):** `core.tscn`'e antivirus terminali (StaticBody3D, batı duvarı) ve girişin dışında
  `CheckpointEntry` (güney koridoru, z 41) eklendi. Kapı (`ArenaGate`) `door_barrier` grubunda, bake onu yok sayar.
  Bir sonraki navmesh bake'i terminalin küçük gövdesini içerir; boss arenada kaldığı için sorun değil.
- **Öğretici CS bölümleri (aşama 12, x ↔ y):** bölümlerin çoğu y'nin sahnelerine konur (bölgeler, gizli odalar,
  `RepairTerminal`). Storage toplayıcı kilidi (12.4) kasa şalterinin yerine geçer (`storage_interactions.tscn`).
  Memory bit plakalarının (12.5) sahibi seçilmedi: y mi yapar, x mi (y'nin onayıyla)? Tamir terminallerine shell
  görevi (12.6-12.8) `RepairTerminal`'e bir kanca ister. 12.16 sistem olaylarında düşman doğuşu y'nin düşmanlarıyla.
