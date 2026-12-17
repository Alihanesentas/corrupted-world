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
- [ ] **7.4** Combo açılımları (level'e bağlı). **S** · [K] · Sahip: y
- [ ] **7.5** Progression ekranı (Tab): stat dağıtma, skill listesi. **M** · R: UI · Sahip: y
- [ ] **7.6** Pickup'lar: data (XP), heal. **S** · R: Fizik · Sahip: y
- [ ] **7.7** Yan görevler: ana yoldan sapınca bulunan isteğe bağlı görevler (ör. kayıp veri toplama, gizli terminal, bir NPC'nin isteği). Ödül XP, skill ya da kestirme. Görev listesi HUD'da. **M** · R: Core loop, Level · Sahip: ?
  > 10 Ara 2026 (x): açık dünya keşfini ödüllendirmek için. Yerleri 1.13 harita tasarımıyla birlikte seçilir.
  > 11 Ara 2026 (y): ilk yan görev yeri karantina odası (`world/regions/quarantine.tscn`): 3 veri parçası, Worm sürüsü alarmı,
  > isteğe bağlı kayıt terminali, ödül XP + can. Akış `docs/design.md` → "Hidden path". Sahip hâlâ atanmadı.
  > 11 Ara 2026 (y): ikinci yan görev yeri ölü bağlantı odası (`world/regions/dead_link.tscn`): Bug + tek Worm, < = > router
  > sırası, ipucu kuzey duvarında, ödül Clock +1 + XP. Akış `docs/design.md` → "Hidden room: dead link". Sahip hâlâ atanmadı.
  > 11 Ara 2026 (y): üçüncü yan görev yeri Geri Dönüşüm Kutusu (`world/regions/recycle_bin.tscn`): Bug + 2-3 Worm + Trojan,
  > 4 dosyadan biri sahte (köşede Trojan), ödül Integrity +1 + imza. Akış `docs/design.md` → "Hidden room: recycle bin". Sahip hâlâ atanmadı.

### Öğretici bulmacalar (x, 17 Ara 2026)
Bilgisayar bilgisi isteyen ve öğreten bulmacalar. Fikir ve araştırma: `docs/learning-design.md`.
> **Karar (x, 17 Ara 2026), 7 sorunun hepsinde önerilen seçenek:**
> 1. Paket: Hub ilk kapı, Storage toplayıcı kilidi, Core kapı mantığı, Memory bit plakaları (7.8-7.12).
>    Yedek fikirler (Network yönlendirme tablosu, Memory pointer zinciri) şimdilik yok.
> 2. Ana yolda zorunlu; her bulmacada ipucu terminali (`man` sayfası) ve kademeli ipucu.
> 3. Yanlış denemede ceza yok: devre sıfırlanır, 2 yanlıştan sonra daha açık ipucu gelir.
> 4. Görünüm: mantık devreleri ekrandaki ASCII terminal panelinde; Memory bitleri dünyada plaka olarak.
> 5. Kurma biçimi: kablolar sabit, oyuncu boş yuvaya kapı türü seçer (AND, OR, XOR, NOT, gerekirse NAND).
> 6. Kontrol: "Test" tüm doğruluk tablosunu satır satır dener; hepsi doğruysa açılır.
> 7. Panel açıkken oyun durur.
> Çözülünce panel tek satırda ne kurulduğunu söyler (ör. "You just built a full adder").

- [ ] **7.8** Bulmaca motoru ve devre paneli: `CircuitPuzzle` Resource (.tres: girişler, yuvalar, sabit kablolar, beklenen doğruluk tablosu, ipuçları, `man` metni), ASCII panel (CanvasLayer), Test, kademeli ipucu, açıkken oyun durur. **L** · R: UI, Kod mimarisi · Sahip: x
- [ ] **7.9** Hub ilk kapı: Guide'ın yanında tek yuvalı NOT / AND devresi; paneli ve doğruluk tablosunu öğretir. 7.8'e bağlı. **S** · Sahip: x (Hub sahnesine yerleşim y'nin onayıyla)
- [ ] **7.10** Storage toplayıcı kilidi: kasa kapısı önce half adder (2 yuva), sonra full adder (5 yuva) ile açılır; yanında `man adder` terminali. 7.8'e bağlı. **M** · Sahip: x · y'nin onayı: kasa kapısı ve şalteri y'nin (7.1, `storage_interactions.tscn`)
- [ ] **7.11** Core kapı mantığı: üç bölge lambası A, B, C giriş; kapı sadece 111'de açılmalı, oyuncu (A ? B) ? C yuvalarını doldurur. Core kapısının (1.7) üstüne gelir. 7.8'e bağlı. **S** · Sahip: x
- [ ] **7.12** Memory bit plakaları: duvarda hedef adres (ör. `0x2A`), yerde bit 7..0 için 8 plaka; basınca bit yanar, duvardaki değer canlı hex olur; eşleşince rampa kapısı açılır. **M** · R: Fizik · Sahip: ? (Memory y'nin; y yapar ya da y'nin onayıyla x)
