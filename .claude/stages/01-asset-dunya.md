## Aşama 1 — Temel asset'ler ve dünya
Önce görünüm ve ölçek, sonra bloklama, sonra giydirme.

- [ ] **1.1** Art direction: bölge renk paletleri (Memory/Network/Storage/Core), ASCII karakter setleri, monospace font seçimi (lisanslı). `docs/art-direction.md`. **S** · Sahip: ?
- [ ] **1.2** Karakter asset araştırması: samuray (rigged, idle/walk/run/attack/dodge/hit/death), Bug, Worm, Helper NPC, guide, Virus boss. Yoksa primitive/prosedürel alternatif. Lisanslar `assets/CREDITS.md`'ye. **M** · Sahip: ?
- [ ] **1.3** Çevre asset araştırması: modüler tech/sci-fi kit, prop'lar (terminal, kapı, kutu, pickup, kablo, sunucu rafı). **M** · Sahip: ?
- [ ] **1.4** Import hattı: glTF import ayarları, ölçek kontrolü, collision üretimi, materyal düzeni, klasör yerleşimi. **S** · Sahip: ?
- [ ] **1.5** Harita layout taslağı: hub + Memory + Network + Storage + Core, yol akışı, landmark'lar, düşman ve NPC yerleri, 5-10 dk oynanış. Diyagram. **M** · [P] · R: Level · Sahip: ?
- [ ] **1.6** Greybox: CSG/GridMap ile bloklama, metriklere göre. Eğimler, platformlar, engeller. **L** · R: Level · Sahip: ?
- [ ] **1.7** Bölge giydirme: modüler asset yerleşimi, her bölgeye ayırt edici kimlik. **L** · R: Level · Sahip: ?
- [ ] **1.8** Işık ve ortam: `WorldEnvironment`, bölge ışıkları, oyuncuyu yönlendiren ışıklar, gölge ayarları (performans). **M** · R: Level · Sahip: ?
- [ ] **1.9** Collision ve layer ataması (statik dünya = layer 1). **S** · R: Fizik · Sahip: ?
- [ ] **1.10** NavMesh: `NavigationRegion3D`, agent yarıçap/yükseklik, tüm level bake, kopuk alan kontrolü. **M** · [P] · R: AI, Level · Sahip: ?
- [ ] **1.12** Kaba ASCII shader denemesi: greybox'ın üstünde ilk versiyon. Renk ve kontrast kararları (1.1, 1.7, 1.8) shader altında doğrulansın. Sonra 2.2'de düzgün hali yazılır. **S** · Sahip: ?
- [ ] **1.11** Dolaşma testi: basit kapsül kontrolcüsü ile tüm haritada yürüme ve ölçek kontrolü. **S** · Sahip: ?
