## Aşama 10 — Ses

- [x] **10.1** Audio bus düzeni (Master, Music, SFX), ses ayarının bus'lara bağlanması. **S** · R: Ses · Sahip: x
  > 17 Ara 2026 (x, y'den devraldı, branch `x/adaptive-music`): `default_bus_layout.tres` Master / Music (kapalı
  > low-pass efekti) / SFX. Menü ve pause'a `music` kaydırıcısı (`VolumeSlider`, `bus_name = Music`).
- [x] **10.2** Müzik: menü, keşif, dövüş, boss. **S** · R: Ses · Sahip: x
  > 17 Ara 2026 (x, y'den devraldı): duruma göre değişen techno. Kendi synth aracımız `tools/make_music.gd` 8 ölçülük
  > 128 BPM katmanlar üretir (pad, perc, kick, bass, lead, danger, menu, sting; toplam ~1,2 MB OGG). `Music` autoload
  > (`audio/music_director.gd` + kural `audio/music_mix.gd`) katmanları senkron çalar, sadece seslerini açıp kısar:
  > keşifte pad + hafif hat, vuruşlar "heat" biriktirir ve kick → bass → lead sırayla girer, can %30 altında danger +
  > boğuk ses, pause'da kısık + boğuk, takedown öldürmesinde drop sting. Boss için `Music.set_boss()` (PR #65 bağlar).
  > Ayrıntı: architecture.md "Müzik ve ses bus'ları". Test: `tools/tests/test_music.gd`.
  > 17 Ara 2026 (x'in geri bildirimi): müzik 6 dB kısıldı; crescendo (heat yavaş tırmanır, `swell` yükselişi, low-pass
  > heat ile açılır, sakinken katmanlar %70); oyuncuyu fark eden düşman sayısı heat tabanı verir (`EngagedEnemies`);
  > konuşma/bulmaca için sakin `puzzle` katmanı (`Events.dialogue_*`, `Music.set_puzzle()`), dövüş kazanır.
- [x] **10.3** Bölge ambiyansları (3D konumsal). **S** · R: Ses · Sahip: x
  > 17 Ara 2026 (x, y'den devraldı): bölge başına kendi synth'imizle üretilmiş drone döngüsü (`amb_hub`, `amb_memory`,
  > `amb_network`, `amb_storage`, `amb_core`, `amb_quarantine`; DeadLink → network, RecycleBin → storage). `Sfx`
  > autoload'un `Ambience` yardımcısı oyuncunun en yakın bölgesine 2 sn çapraz geçer. 3D konumsal değil, bölgeye bağlı
  > yatak sesi (ASCII görünümde yeterli). Test: `tools/tests/test_sfx.gd`.
