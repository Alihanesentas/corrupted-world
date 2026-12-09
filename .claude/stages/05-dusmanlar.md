## Aşama 5 — Düşman NPC'ler
AI kriteri 25 puan: en kritik aşama. Tasarım kararlarını insan verir.

- [ ] **5.1** `Perception`: görüş konisi + line-of-sight raycast + duyma (`NoiseEmitter`). **M** · [P] · R: AI · Sahip: ?
- [ ] **5.2** Navigasyon sarmalayıcısı: `NavigationAgent3D`, takılma tespiti ve yeniden yol bulma, avoidance. **M** · [P] · R: AI · Sahip: ?
- [ ] **5.3** Alarm yayılımı: düşman oyuncuyu görünce yakındakileri uyarır. **S** · [P] · R: AI · Sahip: ?
- [ ] **5.4** Bug: Patrol → Investigate → Chase → Attack → Return. **L** · R: AI · Sahip: ?
- [ ] **5.5** Worm: sürü ve çevreleme (Wander → Alerted → Surround → Attack → Retreat). **L** · [P] · R: AI · Sahip: ?
- [ ] **5.6** Trojan: Disguised → Reveal → Chase → Attack. **M** · [K] · R: AI · Sahip: ?
- [ ] **5.7** Düşman animasyonu: hıza bağlı blend, hit reaction, ölüm. **M** · R: AI, Görsel · Sahip: ?
- [ ] **5.8** World-space can barı. **S** · R: UI · Sahip: ?
- [ ] **5.9** Düşman 3D sesleri (yaklaşma, saldırı, ölüm). **S** · R: Ses · Sahip: ?
- [ ] **5.10** Yerleşim ve zorluk eğrisi: bölgelere göre düşman sayısı ve tipi. **S** · R: Level · Sahip: ?
