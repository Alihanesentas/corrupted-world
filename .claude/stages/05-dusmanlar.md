## Aşama 5 — Düşman NPC'ler
AI kriteri 25 puan: en kritik aşama. Tasarım kararlarını insan verir.

- [x] **5.1** `Perception`: görüş konisi + line-of-sight raycast + duyma (`NoiseEmitter`). **M** · [P] · R: AI · Sahip: y
  > `ai/perception.gd`: sadece bilgi verir (`target_spotted`, `target_lost`, `noise_heard`, `suspicion_changed`), karar 5.4'te. Kararlar (y, 14 Ara): 12 m / 90°, görme saniyede 10 kez (mesafe → yatay açı → raycast, sadece world), şüphe göstergesi (3 m'de anında, menzil ucunda 0,8 sn, kaybetme 1 sn), duyma erişimi = ses yarıçapı × hearing_radius / 8, duvar arkasında × 0,5, "enemy" grubunun sesleri sayılmaz. Debug: `ai/perception_debug.gd`. Deneme: walk_test gözcüsü. Test: `tools/tests/test_perception.gd` (30/30). Sunum: `pres/07-algilama`.
- [x] **5.2** Navigasyon sarmalayıcısı: `NavigationAgent3D`, takılma tespiti ve yeniden yol bulma, avoidance. **M** · [P] · R: AI · Sahip: y
  > `ai/navigation.gd` (`EnemyNavigation`): karar vermez, `go_to(hedef, hız)` / `stop()`; gövdeyi o yürütür (ivme, yerçekimi, dönüş, `move_and_slide`), `movement_enabled` + `apply_knockback()` vuruş tepkisi için. Kararlar (y, 14 Ara): takılma 1 sn / 0,3 m / 2 deneme (~3 sn), Godot RVO avoidance, itilebilir kutuda `NavigationObstacle3D`, ulaşılamaz hedef (kapalı kapı) → `path_not_found` + dur, havadaki hedef → en yakın yürünebilir nokta. Deneme: walk_test takipçisi (F). Test: `tools/tests/test_navigation.gd` (24/24, gerçek harita). Sunum: `pres/08-navigasyon`.
- [ ] **5.3** Alarm yayılımı: düşman oyuncuyu görünce yakındakileri uyarır. **S** · [P] · R: AI · Sahip: y
- [x] **5.4** Bug: Patrol → Investigate → Chase → Attack → Return. **L** · R: AI · Sahip: y
  > `enemies/bug/` (`bug.tscn`, `bug.gd`, `states/`, `bug_data.tres`): Perception + EnemyNavigation + ortak component'ler; Hit ve Dead her durumdan. Kararlar (y, 14 Ara): devriye 1,8 / kovalama 3,8 m/s, can 50, ısırık 10 hasar, menzil 1,4 m, 1,2 sn bekleme; şüphe 0,5'te ya da ses duyunca araştırma, 3 sn bakınma; kaybedince son görüldüğü yere kovalama hızıyla; arkadan vurulunca vuruşun geldiği yere kovalama hızıyla, fark etmişse Chase; görülen ama ulaşılamayan oyuncu için Patrol/Return'de 2 sn'de bir yol kontrolü. Deneme: `enemies/bug/bug_test.tscn` (gerçek oyuncu + sahnede NoiseEmitter). Test: `tools/tests/test_bug.gd` (34/34, gerçek harita, rampalar dahil).
- [ ] **5.5** Worm: sürü ve çevreleme (Wander → Alerted → Surround → Attack → Retreat). **L** · [P] · R: AI · Sahip: y
- [ ] **5.6** Trojan: Disguised → Reveal → Chase → Attack. **M** · [K] · R: AI · Sahip: y
- [ ] **5.7** Düşman animasyonu: hıza bağlı blend, hit reaction, ölüm. **M** · R: AI, Görsel · Sahip: y
- [ ] **5.8** World-space can barı. **S** · R: UI · Sahip: y
- [ ] **5.9** Düşman 3D sesleri (yaklaşma, saldırı, ölüm). **S** · R: Ses · Sahip: y
- [ ] **5.10** Yerleşim ve zorluk eğrisi: bölgelere göre düşman sayısı ve tipi. **S** · R: Level · Sahip: y
