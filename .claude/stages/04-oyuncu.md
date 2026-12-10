## Aşama 4 — Oyuncu mekanikleri

- [ ] **4.1** Oyuncu kontrolcüsü (hafif figür): `CharacterBody3D`, ivmelenme/yavaşlama, zıplama, eğim, coyote time. **M** · [P] · R: Kontrol · Sahip: ?
- [ ] **4.2** Kamera rig: yüksek, izometriğe yakın takip kamerası (≈50°, dar FOV), yumuşak takip, scroll zoom (2.3'e bağlanır), oyuncunun önündeki duvarları saydamlaştırma. Mouse ile nişan noktası (zemine ray). Ölçüler `level-metrics.md`. **M** · [P] · R: Kontrol · Sahip: ?
- [ ] **4.3** Oyuncu animasyonu: `AnimationTree`, idle/walk/run blend + aksiyon state'leri. **M** · R: Görsel · Sahip: ?
- [ ] **4.4** Dodge: i-frame, cooldown. **S** · R: Kontrol · Sahip: ?
- [ ] **4.5** Dövüş: veri kablosu ve yazılım araçlarıyla combo'lar (hafif 3 vuruş, ağır saldırı), mouse yönüne saldırı, kablonun prosedürel çizimi ve fiziği (kendi kodumuz), input buffer, hitbox açık pencereleri (`AttackData`). Araç seti tasarım kararı (insana sorulur). **L** · [P] · R: Kontrol, Görsel · Sahip: ?
- [ ] **4.6** Repair strike: düşmana ekstra hasar, terminali tamir eder. **S** · Sahip: ?
- [ ] **4.7** Game feel: hitstop, kamera sarsıntısı, knockback. **M** · R: Görsel · Sahip: ?
- [ ] **4.8** Etkileşim: `interact` ile terminal/NPC, `RigidBody3D` kutuları itme. **S** · R: Fizik · Sahip: ?
- [ ] **4.9** Ölüm, checkpoint ve respawn. **S** · R: Core loop · Sahip: ?
- [ ] **4.10** Oyuncu sesleri: adım, kablo, dodge, hasar. **S** · R: Ses · Sahip: ?
