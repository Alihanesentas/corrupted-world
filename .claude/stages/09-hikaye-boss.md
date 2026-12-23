## Aşama 9 — Hikaye, intro ve boss

- [ ] **9.1** Senaryo ve diyalog metinleri. **M** · Sahip: y
- [x] **9.2** Intro sahnesi: sistem çöküşü → kontrolün oyuncuya geçmesi. **M** · Sahip: y → x (19 Ara, x'in isteği)
  > 23 Ara (x, hepsi a): intro ve outro hikayeyi anlatan 2D ASCII panellerle yeniden yapıldı (`cinematics/story/`).
  - 19 Ara (x/cinematics, kararların hepsi a): oyun motorunda ASCII sinematik, veri dosyasıyla (`cinematics/`). Intro 46 sn (açılış logu, virüs Core'a bulaşıyor, üç bölge bozuluyor, repair.exe Hub'da doğuyor), outro 39 sn (Core onarılıyor, bölgeler ışıkla geri geliyor, öğrenilenler, "TO BE CONTINUED..."). Esc basılı tutunca atlanır; izlenen sinematik sonra kısa haliyle oynar (intro 14 sn). Test: `test_cinematics` 11.
- [x] **9.3** Virus boss: fazlar + oyuncu alışkanlığına adaptasyon. **L** · [P] · R: AI · Sahip: x
  > Karar (x, 16 Ara 2026), önerilen seçeneklerin hepsi:
  > 1. **Ne öğreniyor:** boss'a hangi silahla vurulduğunu sayar (blade, cable, hook, hammer); çoğunluktaki silaha
  >    direnç kazanır ve o silaha özel karşı hareket yapar. Oyuncunun dodge yönünü (sol/sağ/geri) de sayar, o tarafa
  >    saldırır. Sayaçlar F1 debug'da ve HUD'da görünür ("virus learned: CABLE").
  > 2. **Fazlar:** 3 faz, can %66 ve %33'te geçiş. Faz 1: yakın dövüş + Bug çağırma. Faz 2: arenada glitch alanları
  >    (bozulma shader'ı 2.4). Faz 3: öğrenilen karşı hareketler sıklaşır.
  > 3. **Antivirus imzası:** arenadaki terminalde [E] (3.6 `Interactable`) ile boss'un öğrendiği direnci bir kez sıfırlar.
  >    İmza bayrağı 7.1'de gelecek; terminal bayrağı tek bir yerden okur.
  > 4. **Model:** mevcut quadshell (`virus_boss_model.tscn`) 4-5 m'ye büyütülür, "bozuk" ASCII seti.
  > 5. **Fazlar kodda:** tek düz `StateMachine`; faz üst katmanda bir değişken (`VirusPhases`), state'ler saldırı
  >    seçerken faza bakar.
  > **Sonuç** (16 Ara 2026, x, branch `x/virus-boss`, sunum `pres/20-virus-boss/`): `enemies/virus_boss/`. State'ler Dormant,
  > Chase, Melee, Summon, Glitch, Repulse, Lunge, Shift, Dead. `VirusHabits` son 12 vuruşun silahını ve son 6 dodge'un yanını
  > sayar; en az 6 vuruşta %60 çoğunluk = öğrenilen silah (o silahın hasarı ×0,5, `VirusHurtbox`), en az 3 dodge'da %50 = öğrenilen
  > yan (Melee ve ilk glitch alanı oraya, `lead_point`). `VirusTactics` faza göre seçer: faz 1 Melee + Bug çağırma, faz 2 + glitch
  > alanları (`GlitchZone`: 1 sn uyarı, 3,5 sn hasar), faz 3 karşı hareket şansı %85. Karşı hareket öğrenilen silaha göre: blade/
  > hammer → Repulse (5 m itme dalgası), cable/hook → Lunge (uzaktan atılma). Faz geçişi Shift: 1,6 sn dokunulmaz, sonra itme.
  > `VirusBar` (CanvasLayer 14): HP, faz, "virus learned: CABLE + dodge LEFT"; F1'de sayaçlar. Antivirus terminali 9.4'te.
  > Testler: `test_virus_boss.gd` (29), `test_virus_habits.gd` (29). Glitch alanı shader'ı (2.4) henüz yok: alan şimdilik yanıp
  > sönen disk.
- [x] **9.5** Boss adaleti: okunur hazırlıklar, vuruş yardımı, sendeleme, faz faz açılan hareketler. **M** · [P] · R: AI · Sahip: x
  > Karar (x, 18 Ara 2026), önerilen seçeneklerin hepsi (B1-B5 a):
  > 1. **Vuruş yardımı (B1):** boss'a 7 m ve 60° içinden kilitlenir, kesin kilit yok; oyuncu gövdenin kenarında durur.
  > 2. **Uyarı (B2):** her saldırı hazırlığında "!" + kırmızı parıltı (`AttackTell`) ve yerde ASCII tehlike alanı (swing yayı,
  >    lunge çizgisi, repulse halkası).
  > 3. **Tahmin (B3):** `lead_point` sadece faz 3'te ve yarı mesafeyle; lunge hazırlığı 0,8 sn.
  > 4. **Geri bildirim (B4):** her vuruşta parıltı ve sarsıntı; her 60 hasarda 0,8 sn sendeleme (poise).
  > 5. **Faz öğretir (B5):** faz 1 swing + çağırma, faz 2'ye lunge + glitch eklenir, faz 3'te hepsi; faz 3'te hazırlıklar
  >    %15 kısa ama 0,5 sn'nin altına inmez.
  > **Sonuç** (18 Ara 2026, x, branch `x/boss-fairness`, sunum `pres/22-boss-adaleti/`): `AttackAssist` "Big targets" grubu (`boss` grubu, 7 m, 60°, 2,6 m'de
  > durur). `VirusGroundTell` (yeni): hazırlık süresince dolan yarı saydam alan, hareketin gerçek erimiyle aynı boy (swing
  > 3,5×4 m, lunge 9 m çizgi, halka r 5). `VirusBoss.telegraph(sn, alan)` / `end_telegraph()`; vuruş çıktığı an ya da state
  > değişince uyarı kalkar. `VirusHabits.lead_from_phase` 3, `lead_distance` 1,25. `VirusMoves`: `lunge_windup` 0,8, `poise` 60,
  > `stagger_time` 0,8, `fast_windup_scale` 0,85, `min_windup` 0,5. Yeni state `Stagger` (animatörde Hit klibi); sendelerken
  > gelen hasar sayılmaz (kilitlenme yok). `VirusTactics.move_from_phase`: Lunge 2, Repulse 3 (glitch zaten faz 2+, çağırma
  > faz 1-2). Kamera sarsıntısı zaten silahın `shake` değeriyle her vuruşta geliyordu, ek kod yok.
  > Testler: `test_virus_boss.gd` (52), `test_virus_habits.gd` (33), `test_attack_assist.gd` (10).
- [x] **9.6** Boss zorluk testi: iki botla (kusursuz, 0,3 sn geç kaçan) dövüşün kazanılma oranı ve süresi. **S** · R: AI · Sahip: x
  > Karar (x, 18 Ara 2026, B6 a): headless test; kusursuz bot %100, geç bot %60-80 kazanmalı, dövüş 90-150 sn.
  > İlk ölçüm: iki bot da 0/6 (iki Bug + boss, 0,6 sn dodge beklemesinden sık saldırıyordu).
  > Karar (x, 18 Ara 2026, "hepsini yap"): 1) boss ve Bug'lar `CombatDirector`'da tek saldırı sırasını paylaşır,
  > saldırılar arası en az 0,5 sn (`one_queue`), dodge beklemesi 0,4 sn; 2) boss dövüşünde tek Bug, ısırığı 5;
  > 3) Bug'ı takedown ile bitirmek 15 can verir. Geç bot uyarı çıktıktan 0,3 sn sonra kaçar (tepki botu).
  > **Sonuç** (18 Ara 2026, x, branch `x/boss-difficulty-test`): `tools/tests/test_boss_difficulty.gd`. Üçü birlikte
  > boss'u kusursuz oyuna kolay yaptı, geç bota hâlâ zordu; sayılar testle ayarlandı: boss canı 1000, vuruş 7,
  > glitch tik 4. Üç koşu: kusursuz 4/4, geç bot 12-15/20, kazanılan dövüş ortancası 97-103 sn. Test, gerçek
  > milisaniyeyle süren vuruş duraksamasını kapatır (yoksa sonuç makine yüküne göre oynuyordu).
- [x] **9.4** Boss arenası ve final sekansı → Victory. **M** · R: Level, Core loop · Sahip: x
  > 10 Ara 2026 (x): boss son görev; Core kapısı ana görevler bitince açılır (7.1), boss ölünce oyun biter (Victory).
  > Karar (x, 16 Ara 2026), önerilen seçenekler:
  > 6. **Arena yeri:** Core bölgesinin merkezi (`core.tscn` → `BossSpawn`).
  > 7. **Arena kapanır:** dövüş başlayınca giriş kapanır, boss ölünce açılır. Oyuncu ölürse kapı açılır, boss canı
  >    dolar ve başa döner.
  > 8. **Boss ölünce:** ~3 sn final: boss yavaş çekimde ASCII parçalara ayrılır, Core "repaired", sonra
  >    `Events.boss_defeated` → Victory.
  > **Sonuç** (16 Ara 2026, x, branch `x/virus-boss`): `core.tscn` → `VirusBoss` (BossSpawn) + `Arena` (`BossArena`,
  > `world/arena/`). İçeri 2,5 m girince (`Trigger` r 12,5) `ArenaGate` yerden kalkar, terminal kurulur, dövüş başlar. Oyuncu
  > ölünce boss eve döner, can/faz/öğrenme sıfırlanır, kapı iner; oyuncu girişin dışındaki `CheckpointEntry`'de doğar. Boss
  > ölünce 3 gerçek sn ×0,25 yavaş çekim, `GlyphShatter` (70 magenta parça), `CoreHeart.restore()`, sonra kapı açılır ve
  > `Events.boss_defeated` → VICTORY. Antivirus terminali (`AntivirusTerminal`, batı duvarı): dövüşte, imza varsa ve boss bir şey
  > öğrenmişse deneme başına bir kez öğrenileni siler. İmza bayrağı 7.1'de yok: terminal `RegionState.has_signature()`'ı arar,
  > yoksa sadece `debug_has_signature` (Inspector) çalışır (bkz. `docs/pending-decisions.md` D). Test: `test_boss_arena.gd` (26).
  > **Not:** `game/game.tscn`'de WorldNavigation yok (architecture.md 7.1 notu); oyunda boss da diğer düşmanlar gibi o eklenince yürür.
