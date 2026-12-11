## Aşama 2 — Shader ve görsel katman
Yön (9 Ara 2026): soluk renk (`tint_saturation` ≈ 0,35), ASCII her zaman açık, yüksek kamera. Bkz. `docs/art-direction.md`.
10 Ara 2026 (x): hücre 8 px (glif 3×3 örnekle küçültülüyor), renk soluk kalır; model ayrımı karakter setleriyle yapılır.

- [ ] **2.1** Karakter atlası: monospace fonttan parlaklık sıralı karakter texture'ı (` .:-=+*#@`). **S** · Sahip: x
- [ ] **2.2** ASCII post-process shader: hücre → parlaklık → karakter → renk. Inspector'dan hücre boyutu ve kontrast. **L** · [P] · R: Görsel · Sahip: x
- [ ] **2.3** Zoom'a bağlı ayrıntı: ASCII her zaman açık, yakınlaşınca hücre büyür (karakterler okunur), uzaklaşınca yoğun doku. Yumuşak geçiş. (9 Ara 2026: eski "uzakta normal 3D" fikri kalktı.) **M** · R: Görsel · Sahip: x
- [ ] **2.4** Bozulma (corruption) efekti: tamir edilmemiş bölgede glitch, tamirden sonra temiz görünüm. **M** · Sahip: x
- [ ] **2.5** VFX: sembol parçacıkları (vuruş), ölümde sembollere dağılma, pickup parıltısı. **M** · R: Görsel · Sahip: x
  > İstek (x, 11 Ara): ölüm biraz "kanlı" olsun ama konsepte uygun: öneri **veri kanı**, kırmızı/magenta bozuk glifler (`# % & @`) fışkırır, yerde kısa süre kalan glif lekeleri. Detay 2.5'te x ile.
- [ ] **2.6** Malzeme/düşman/bölgeye özel karakter setleri (mask pass): zemin dokusu, düşman "bozuk" seti, bölge setleri. 9 Ara 2026: renk soluklaştığı için artık çekirdek özellik, kesilmez. **L** · Sahip: x
  > 10 Ara 2026 kararı (x): **maske geçişi.** İkinci kamera her modeli düz bir kimlik rengiyle hücre çözünürlüğünde (~200×112) bir SubViewport'a çizer; ASCII shader hücrenin kimliğine göre seti seçer. Renk tonuna göre seçim reddedildi (ışık/bölge renkleri karıştırır).
  > 10 Ara 2026 (x, harita önizlemesi sonrası): her model (oyuncu, Bug, Worm, Helper, Guide, boss) kendi ASCII karakterleriyle çizilir, modeller glif şeklinden ayırt edilir.
- [ ] **2.7** Performans kontrolü: shader + ışık ile M1'de FPS. **S** · R: Build · Sahip: x
- [ ] **2.8** Derinlik ve parlaklık: ASCII görüntüye derinlik hissi (depth buffer: uzak yüzeyler daha sönük/seyrek glif, yakın kenarlar belirgin) ve genel ASCII parlaklığının ayarı. Inspector'dan ayarlanır. **M** · R: Görsel · Sahip: x
  > 10 Ara 2026 (x, harita önizlemesi sonrası): şu anki görüntü düz ve sönük.
  > 11 Ara 2026: `rendering/ascii/ascii_post.gdshader` (derinlik kenarı, derinlikle sönme, 5 px hücre, exposure/gamma) main'de (#19). Önizleme: `rendering/previews/character_lineup.tscn` (E = ASCII aç/kapa), `rendering/previews/ascii_map_preview.tscn`. **Açık:** x görüntüyü onaylayınca kutu işaretlenir.
