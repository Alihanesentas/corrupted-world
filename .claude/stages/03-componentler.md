## Aşama 3 — Temel component'ler ve altyapı
Mekaniklerin ve AI'ın üstüne kurulacağı ortak parçalar.

- [ ] **3.1** `Events` sinyal otobüsü (bkz. `architecture.md`). **S** · [P] · R: Mimari · Sahip: ?
- [ ] **3.2** `GameState` iskeleti: state enum, sahne geçiş fonksiyonu (akışı Aşama 8'de doluyor). **S** · R: Core loop · Sahip: ?
- [ ] **3.3** `HealthComponent`, `Hitbox`, `Hurtbox`. **M** · [P] · R: Fizik, Mimari · Sahip: ?
- [ ] **3.4** Veri Resource'ları: `EnemyData`, `AttackData`, `SkillData`, `StatBlock`. **S** · R: Mimari · Sahip: ?
- [ ] **3.5** `StateMachine` + `State` temel sınıfı (oyuncu ve AI ortak kullanır). **M** · [P] · R: AI, Mimari · Sahip: ?
- [ ] **3.6** `Interactable` temeli: Area3D, prompt metni, `interact()`. **S** · R: Fizik · Sahip: ?
- [ ] **3.7** `NoiseEmitter`: ses olayı yayar (duyma için). **S** · R: AI · Sahip: ?
- [ ] **3.8** Debug araçları: kafa üstü state etiketi, görüş konisi ve duyma yarıçapı çizimi, FPS göstergesi. Tek tuşla aç/kapa. **M** · Sahip: ?
  > Demoda AI'ı anlatmanın en kolay yolu bu. AI puanının görünür olmasını sağlar.
