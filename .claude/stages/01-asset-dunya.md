## Aşama 1 — Temel asset'ler ve dünya
Önce görünüm ve ölçek, sonra bloklama, sonra giydirme.
Görsel kaynak kararı: **hibrit**. Karakterler (rig + animasyon) hazır CC0 paketlerden,
çevre ve prop'lar primitive/prosedürel. Bölge sahneleri ayrı: `world/regions/<bölge>.tscn`.

Sıra: 1.1 → (1.2, 1.3) → 1.4 · 1.5 → 1.6 → (1.9, 1.10, 1.11, 1.12) · (1.4 + 1.6) → 1.7 → 1.8

- [x] **1.1** Art direction: bölge renk paletleri (Memory/Network/Storage/Core), ASCII karakter setleri, monospace font seçimi (lisanslı). `docs/art-direction.md`. **S** · Sahip: x
- [ ] **1.2** Karakter asset araştırması: oyuncu (hafif figür; rigged, idle/walk/run/attack/dodge/hit/death), Bug, Worm, Helper NPC, guide, Virus boss. Yoksa primitive/prosedürel alternatif. Lisanslar `assets/CREDITS.md`'ye. **M** · Sahip: x
  > 9 Ara 2026: KayKit Knight silindi. Yeni samuray = Grab3D (CC0, AI destekli, 295k üçgen, 54 kemik humanoid, sadece walk/run). `player/samurai_model.tscn` 1,80 m, `rendering/value_lift.gdshader` ile gri/parlak. 9 Ara 2026 kararı: oyuncu samuray değil, **hafif figür + veri kabloları** (bkz. `docs/design.md`). Grab3D samuray kaldırıldı. **Oyuncu = Quaternius UAL Standard mankeni** (CC0, 13,7k üçgen, yüzsüz, 43 animasyon: idle/walk/jog/sprint, Roll, Punch_Jab/Cross, Sword_Attack, Spell_Simple_*, Pistol_Aim_*, Hit_Chest/Head, Death01, Jump_*, Fixing_Kneeling, Interact). Wrapper `player/player_model.tscn` 1,80 m, `value_lift` ile açık gri. Kablolar, atkı gibi siluet parçaları primitive olarak eklenecek. Kalan: Bug, Worm, Helper, guide, boss. Eski not: samuray = KayKit Knight (76 animasyon: 2H saldırılar, 4 yönlü dodge, zıplama, hit, death). Kalkan ve tek el kılıçlar gizlenir, katana primitive'lerden, palet `tools/recolor_samurai.gd` ile fildişi/lake/altın. Guide = Mage, sakinler = Rogue_Hooded (renk değişimiyle). Bug/Worm/Helper/boss = primitive + prosedürel animasyon. Model repoda, wrapper `player/samurai_model.tscn` (1,80 m, katana + altın kask süsü).
- [ ] **1.3** Çevre asset araştırması: modüler tech/sci-fi kit, prop'lar (terminal, kapı, kutu, pickup, kablo, sunucu rafı). **M** · Sahip: y
- [x] **1.4** Import hattı: glTF import ayarları, ölçek kontrolü, collision üretimi, materyal düzeni, klasör yerleşimi. **S** · Sahip: x
- [x] **1.5** Harita layout taslağı: hub + Memory + Network + Storage + Core, yol akışı, landmark'lar, düşman ve NPC yerleri, 5-10 dk oynanış. Diyagram. **M** · [P] · R: Level · Sahip: x
- [ ] **1.6** Greybox: CSG/GridMap ile bloklama, metriklere göre. Eğimler, platformlar, engeller. **L** · R: Level · Sahip: y
- [ ] **1.7** Bölge giydirme: modüler asset yerleşimi, her bölgeye ayırt edici kimlik. **L** · R: Level · Sahip: y (Memory, Network) + x (Storage, Core)
- [ ] **1.8** Işık ve ortam: `WorldEnvironment`, bölge ışıkları, oyuncuyu yönlendiren ışıklar, gölge ayarları (performans). **M** · R: Level · Sahip: x
- [ ] **1.9** Collision ve layer ataması (statik dünya = layer 1). **S** · R: Fizik · Sahip: y
- [ ] **1.10** NavMesh: `NavigationRegion3D`, agent yarıçap/yükseklik, tüm level bake, kopuk alan kontrolü. **M** · [P] · R: AI, Level · Sahip: y
- [x] **1.12** Kaba ASCII shader denemesi: greybox'ın üstünde ilk versiyon. Renk ve kontrast kararları (1.1, 1.7, 1.8) shader altında doğrulansın. Sonra 2.2'de düzgün hali yazılır. **S** · Sahip: x
  > Sonuç `docs/art-direction.md` → "Shader check": düşmanlara daha fazla emission, mimariye parlayan kenar şeritleri (1.6 ve 1.7'de uygulanmalı).
- [ ] **1.11** Dolaşma testi: basit kapsül kontrolcüsü ile tüm haritada yürüme ve ölçek kontrolü. **S** · Sahip: y
