## Aşama 9 — Hikaye, intro ve boss

- [ ] **9.1** Senaryo ve diyalog metinleri. **M** · Sahip: y
- [ ] **9.2** Intro sahnesi: sistem çöküşü → kontrolün oyuncuya geçmesi. **M** · Sahip: y
- [ ] **9.3** Virus boss: fazlar + oyuncu alışkanlığına adaptasyon. **L** · [P] · R: AI · Sahip: x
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
- [ ] **9.4** Boss arenası ve final sekansı → Victory. **M** · R: Level, Core loop · Sahip: x
  > 10 Ara 2026 (x): boss son görev; Core kapısı ana görevler bitince açılır (7.1), boss ölünce oyun biter (Victory).
  > Karar (x, 16 Ara 2026), önerilen seçenekler:
  > 6. **Arena yeri:** Core bölgesinin merkezi (`core.tscn` → `BossSpawn`).
  > 7. **Arena kapanır:** dövüş başlayınca giriş kapanır, boss ölünce açılır. Oyuncu ölürse kapı açılır, boss canı
  >    dolar ve başa döner.
  > 8. **Boss ölünce:** ~3 sn final: boss yavaş çekimde ASCII parçalara ayrılır, Core "repaired", sonra
  >    `Events.boss_defeated` → Victory.
