## Aşama 9 — Hikaye, intro ve boss

- [ ] **9.1** Senaryo ve diyalog metinleri. **M** · Sahip: y
- [ ] **9.2** Intro sahnesi: sistem çöküşü → kontrolün oyuncuya geçmesi. **M** · Sahip: y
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
  > **Sonuç** (16 Ara 2026, x, branch `x/virus-boss`, sunum `pres/18-virus-boss/`): `enemies/virus_boss/`. State'ler Dormant,
  > Chase, Melee, Summon, Glitch, Repulse, Lunge, Shift, Dead. `VirusHabits` son 12 vuruşun silahını ve son 6 dodge'un yanını
  > sayar; en az 6 vuruşta %60 çoğunluk = öğrenilen silah (o silahın hasarı ×0,5, `VirusHurtbox`), en az 3 dodge'da %50 = öğrenilen
  > yan (Melee ve ilk glitch alanı oraya, `lead_point`). `VirusTactics` faza göre seçer: faz 1 Melee + Bug çağırma, faz 2 + glitch
  > alanları (`GlitchZone`: 1 sn uyarı, 3,5 sn hasar), faz 3 karşı hareket şansı %85. Karşı hareket öğrenilen silaha göre: blade/
  > hammer → Repulse (5 m itme dalgası), cable/hook → Lunge (uzaktan atılma). Faz geçişi Shift: 1,6 sn dokunulmaz, sonra itme.
  > `VirusBar` (CanvasLayer 14): HP, faz, "virus learned: CABLE + dodge LEFT"; F1'de sayaçlar. Antivirus terminali 9.4'te.
  > Testler: `test_virus_boss.gd` (29), `test_virus_habits.gd` (29). Glitch alanı shader'ı (2.4) henüz yok: alan şimdilik yanıp
  > sönen disk.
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
