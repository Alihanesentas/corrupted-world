## Aşama 7 — İlerleme ve görevler

- [ ] **7.1** Görev/bölge durumu: repair terminalleri, bölge tamir bayrakları, Core kapısı. **M** · R: Core loop, Fizik · Sahip: y
  > 10 Ara 2026 (x): Core (boss) kapısı son aşamada açılır: ana görevler (üç bölge tamiri) bitince. Boss son görevdir.
  > 11 Ara 2026 (y): Memory → Network gizli yolunun gizli duvarı (`HiddenWall`), şalteri (`HiddenWallSwitch`) ve karantina
  > odasının çıkış kapısı (`ShortcutDoor`, 3 veri parçası toplanınca açılır, sonra iki yönlü) da bu görevde yapılır. Greybox'ta açık bırakıldı (1.13).
  > 11 Ara 2026 (y): ölü bağlantı odası (`dead_link.tscn`): Network'teki şalter (`HiddenWallSwitch`), gizli duvar (`HiddenWall`),
  > çıkış kapısı (oda tarafı `CorridorExitDoor`, Network tarafı `HiddenExitDoor`; dışarıdan duvar gibi görünür) ve 3 router'ın
  > sırayla çalışması (`LinkRouter1-3`: < = >, yanlış sırada hepsi söner, baştan başlar) da bu görevde yapılır.
  > 11 Ara 2026 (y): Geri Dönüşüm Kutusu (`recycle_bin.tscn`): Storage çıkmazındaki gizli duvar (`HiddenWall`; bozuk görünüm baştan
  > görünür): kutuyu it (`PushableBlock`) → altındaki zemin şalteri (`HiddenFloorSwitch`) ortaya çıkar → şaltere bas → duvar açılır.
  > Ayrıca sahte dosya / Trojan tetiklemesi (`FakeFile`, `TrojanSpawn`: yaklaşınca açılır), 3 gerçek dosyanın toplanması
  > (`DeletedFile1-3`), çıkış kapısı (oda tarafı `CorridorExitDoor`, güney koridoru tarafı `HiddenExitDoor`; dışarıdan duvar
  > gibi görünür) ve "antivirüs imzası alındı" bilgisi (boss'ta kullanımı 9.3 ile konuşulacak) bu görevde yapılır.
  > 16 Ara 2026 (y): **Memory kısmı bitti** (`y/memory-interactions`): `RegionState` autoload (bayraklar, `all_regions_repaired`),
  > Memory tamir terminali, gizli duvar + şalter, karantina kapısı (`ShardLock`, 3 geçici `DataShard`). Açılanlar ölünce
  > yerinde kalır. Ayrıntı: architecture.md "Bölge etkileşimleri (7.1)".
  > 16 Ara 2026 (y): **Network kısmı bitti** (`y/network-interactions`): Network tamir terminali, gizli duvar + şalter,
  > ölü bağlantı odası (3 router, `RouterSequence`, kuzey duvarda ipucu plakaları, iki çıkış kapısı). Router'lar 3 sn,
  > tamir terminalleri (Memory dahil) 7 sn basılı tutulur (`HoldInteract`). Ödül sadece `link_restored` sinyali (7.2/7.6).
  > **Açık kalanlar:** Storage terminali ve Geri Dönüşüm Kutusu; Core kapısı (x, `RegionState`'i okuyacak).
  > 16 Ara 2026 (y): **y'nin kısmı (Memory, Network, Storage, Geri Dönüşüm Kutusu) bitti, Core kapısı x'te.**
  > 18 Ara 2026 (y): tamir terminali paneli (`y/repair-panel`): E basılı tutulurken ekranın önünde monitör + klavye
  > (`RepairPanel`, CanvasLayer 18): dolum çubuğu (7 sn), bölgenin satırlarını yazan yeşil ekran, tuş basma + kodla üretilen
  > tık sesi, panel açıkken Music bus'ı susar. Sadece terminallerde, router'larda yok. Ayrıntı: architecture.md.
  > 18 Ara 2026 (y): gizli oda cilası (`y/secret-room-polish`): router'larda E basılı tutulurken kablo paneli (`LinkPanel`,
  > CanvasLayer 18; fiş porta ilerler, 3. sn'de oturur, tık sesi, "CONNECTED" 1 sn, müziğe dokunmaz; router sıraya ancak
  > panel kapanınca bildirir). Memory ve Network gizli duvar şalterleri bölge tamir edilmeden açılmaz
  > (`WallSwitch.required_region`, `AccessNotice` CanvasLayer 17'de "ACCESS DENIED..." 3 sn). Storage kasa şalteri serbest.
  > Storage ve Geri Dönüşüm Kutusu: `y/storage-interactions`.
  > Storage (`storage_interactions.tscn`, `storage.tscn`'ye dokunmadan aynı transform'la): kasa kapısı + güneybatıdaki
  > şalter, kasada tamir terminali (7 sn), güney duvarda gizli duvar, güneydoğu çıkmazında fizikle itilen kutu ve altında
  > gizli zemin şalteri (üstüne basınca duvarı açar). Geri Dönüşüm Kutusu: 3 dosya `ShardLock`'lu oda kapısında sayılır
  > ("[E] Locked n/3" → "[E] Open", E ile açılır), açılınca koridor tarafındaki `HiddenExitDoor` da açılır
  > (`recycle_bin_exit`) ve `signature_acquired` bir kez çıkar (Integrity +1: 7.2). Köşedeki 4. dosya sahte (tuzak):
  > yaklaşınca açılır, `TrojanTrigger.triggered` (Trojan 5.6'da). Ayrıntı: architecture.md "Storage ve Geri Dönüşüm Kutusu".
  > Core kapısı x'te kaldı (`RegionState.all_repaired()` + `all_regions_repaired` hazır).
- [x] **7.2** XP, level, stat puanı (`StatBlock`: Integrity, Power, Clock). **M** · [P] · Sahip: y
  > 11 Ara 2026 (y): ölü bağlantı odasının ödülü (`RewardClock`) kalıcı Clock +1 ("bant genişliği yükseltmesi"), yanında XP.
  > 11 Ara 2026 (y): Geri Dönüşüm Kutusunun ödülü (`RewardSignature`) kalıcı Integrity +1 ("antivirüs imzası").
  > 17 Ara 2026 (y): **bitti** (`y/xp-level`). `Progression` autoload: XP düşmandan (`xp_reward`), bölge tamirinden (+100, her
  > bölge bir kez) ve gizli odalardan; eşik 50, 75, 100... (her level +25), artan XP taşınır, her level 1 puan. HUD'a dokunmadan
  > `xp_changed`/`level_up`. Statlar `PlayerStatLink` ile oyuncuya (player/ değişmedi): Integrity +10 can, Power +%8 vuruş,
  > Clock +%5 yürüme. Gizli odalar `StatReward` ile: ölü bağlantı Clock +1 + 60 XP, Geri Dönüşüm Kutusu Integrity +1.
  > Ölünce kalır, yeni oyunda sıfırlanır. Deneme `progression/progression_test.tscn` (K, 7/8/9, F4), test `test_progression.gd`.
  > Sunum `pres/19-xp-level`. Ayrıntı: architecture.md "İlerleme: XP, level, stat (7.2)".
  > **Bilinen eksikler:** takedown hasarı Power ile artmıyor. Clock saldırı hızını etkilemiyor: x `player/player_combat.gd`'ye
  > `attack_speed` çarpanı ekleyene kadar bekliyor (`time_scale = (...) * attack_speed`, 2 satır); sonra `PlayerStatLink` yazar.
  > Sonra: puan dağıtma ekranı 7.5, XP/can eşyaları 7.6, skill'ler 7.3.
- [x] **7.3** Skill'ler: Cache Dash, Ping, Defrag Slash (bölge tamiriyle açılır). **L** · Sahip: y
  > 17 Ara 2026 (y): **bitti** (`y/skills`). Kararlar (y): sadece bölge tamiriyle açılır, level şartı yok; cooldown
  > Cache Dash 4, Ping 8, Defrag 6 sn; Cache Dash fare yönüne 6 m, 15 hasar, dash boyunca dokunulmaz, düşmanların içinden
  > geçer; Ping 6 m, 3 sn parlama + 1 hasarla sersemletme (Power ile artmaz), Perception'a dokunmaz; Defrag 3 m, 20 hasar
  > (Power ile), tek dönüş; isim "Defrag Sweep" (tasarım ve kodla aynı); ayrı cooldown göstergesi yok (7.5 listeler);
  > açılma mesajı 3 sn gecikmeli. `player/` ve HUD değişmedi: `Progression` her oyuncuya `PlayerSkills` sahnesini ekler,
  > her skill ayrı `SkillEffect` çocuğu. Ölü, takedown ya da saldırı sırasında çalışmaz.
  > Deneme `progression/skills_test.tscn` (7/8/9 bölge açar, 1/2/3 skill, F4), test `test_skills.gd`.
  > Ayrıntı: architecture.md "Skill'ler (7.3)". **x'e bağlı:** skill animasyonları, HUD cooldown göstergesi,
  > "new skill" mesajında `display_name`.
  > **Karar (x, 17 Ara 2026):** skill sayısı 5'e çıkar (tuş 1-5); y'nin 1-3'ü aynen kalır, y'nin dosyalarına sadece
  > ekleme yapılır. Skill 4 **Firewall**: 2,5 sn bariyer, hasar alınmaz, değen düşman itilir. Skill 5 **Kill -9**:
  > fare yönünde öndeki en yakın tek düşmana ağır vuruş (40, Power ile), canı %30 ve altındaysa anında ölür, boss
  > infaz edilmez. Açılma level ile: Firewall level 3, Kill -9 level 5. Kaynak sadece cooldown: 12 / 25 sn (enerji barı
  > yok). Hedefleme fare yönü; hedef yoksa basış reddedilir, cooldown başlamaz. HUD'da altta 5 slotlu ASCII şerit
  > (kilitli `[4 ----]`, bekleyen süresiyle), "new skill" mesajı ad + tuş yazar.
  > 17 Ara 2026 (x): **4-5 ve HUD şeridi bitti** (`x/skills-4-5`). Ayrıntı: architecture.md "Skill 4-5 ve HUD skill şeridi".
  > Açık: skill animasyonları (hepsi sadece efekt).
- [x] **7.4** Level-based combo finishers. **S** · [K] · Sahip: y
  > Blade → Cable unlocks at LV 2 and Cable → Blade at LV 3 (`progression/combo_unlocks.tres`).
  > Tab shows the equipped buttons and lock status. Unlocks survive respawn and reset on a new game.
  > Verified in `progression/progression_test.tscn` and `tools/tests/test_combo_unlocks.gd`.
- [x] **7.5** Progression ekranı (Tab): stat dağıtma, skill listesi. **M** · R: UI · Sahip: y
  > 17 Ara 2026 (y): **bitti** (`y/progression-screen`). Kararlar (y): klasör `progression/screen/`; ekranı `Progression`
  > autoload'u kurar (level sahnelerine eklenmez); Tab (`open_progression`, zaten vardı) aç/kapa, Esc kapatır, açıkken oyun
  > durur; PLAYING dışında, başka bir ekran oyunu durdurmuşken ve oyuncu ölüyken açılmaz. Puan önce taslağa konur, Apply'a
  > kadar geri alınır, Apply'dan sonra kalıcı; Apply'sız kapatınca taslak silinir ve sonraki açılışta "unsaved" uyarısı.
  > Skill listesi sadece toplam cooldown gösterir. Sunum yok (7.5 [P] değil). CanvasLayer 19, F2 açıkken okunur.
  > `project.godot`, `player/`, `ui/`, `game.tscn` değişmedi. Deneme `progression/screen/progression_screen_test.tscn`,
  > test `test_progression_screen.gd`. Ayrıntı: architecture.md "Tab ekranı (7.5)".
  > 19 Ara 2026 (x, kararlar hepsi a, y'nin dosyalarına sadece ekleme): perkler (her 2 level'da 3 seçenek, 9 perk), level 10 tavanı, Clock saldırı hızı, Power takedown eşiği, level parıltısı ve kılıç izi. Tab ekranında PERKS bölümü (1-2-3 ile seçim). Ayrıntı: architecture.md "Karakter gelişimi". Test: `test_perks` 17.
- [x] **7.6** Pickup'lar: data (XP), heal. **S** · R: Fizik · Sahip: y
  > 17 Ara 2026 (y): **bitti** (`y/pickups`). Kararlar (y): dokununca alınır (E yok); XP 20, can 25 (sabit); can
  > doluyken heal alınmaz, yerinde kalır; bir oyun boyunca tek sefer (ölünce geri gelmez); mıknatıs yok.
  > `PickupItem` + `XpPickup`/`HealPickup`, sahneler `xp_pickup.tscn`/`heal_pickup.tscn` (mevcut görsellerden miras).
  > y'nin 5 bölgesinde (memory, network, dead_link, quarantine, recycle_bin) bütün marker'lara kondu: 6 XP, 4 heal.
  > Storage ve Core marker'ları boş (x'in sahneleri). Deneme `world/interactables/pickup_test.tscn`, test
  > `test_pickups.gd`. Ayrıntı: architecture.md "Pickup'lar (7.6)".
- [ ] **7.7** Yan görevler: ana yoldan sapınca bulunan isteğe bağlı görevler (ör. kayıp veri toplama, gizli terminal, bir NPC'nin isteği). Ödül XP, skill ya da kestirme. Görev listesi HUD'da. **M** · R: Core loop, Level · Sahip: ?
  > 10 Ara 2026 (x): açık dünya keşfini ödüllendirmek için. Yerleri 1.13 harita tasarımıyla birlikte seçilir.
  > 11 Ara 2026 (y): ilk yan görev yeri karantina odası (`world/regions/quarantine.tscn`): 3 veri parçası, Worm sürüsü alarmı,
  > isteğe bağlı kayıt terminali, ödül XP + can. Akış `docs/design.md` → "Hidden path". Sahip hâlâ atanmadı.
  > 11 Ara 2026 (y): ikinci yan görev yeri ölü bağlantı odası (`world/regions/dead_link.tscn`): Bug + tek Worm, < = > router
  > sırası, ipucu kuzey duvarında, ödül Clock +1 + XP. Akış `docs/design.md` → "Hidden room: dead link". Sahip hâlâ atanmadı.
  > 11 Ara 2026 (y): üçüncü yan görev yeri Geri Dönüşüm Kutusu (`world/regions/recycle_bin.tscn`): Bug + 2-3 Worm + Trojan,
  > 4 dosyadan biri sahte (köşede Trojan), ödül Integrity +1 + imza. Akış `docs/design.md` → "Hidden room: recycle bin". Sahip hâlâ atanmadı.

> 17 Ara 2026 (x): öğretici bulmacalar ve CS bölümleri ayrı aşamaya taşındı: `stages/12-ogretici.md`.
