## Aşama 2 — Shader ve görsel katman
Yön (9 Ara 2026): soluk renk (`tint_saturation` ≈ 0,35), ASCII her zaman açık, yüksek kamera. Bkz. `docs/art-direction.md`.
10 Ara 2026 (x): hücre 8 px (glif 3×3 örnekle küçültülüyor), renk soluk kalır; model ayrımı karakter setleriyle yapılır.

- [ ] **2.1** Karakter atlası: monospace fonttan parlaklık sıralı karakter texture'ı (` .:-=+*#@`). **S** · Sahip: x
  > 14-15 Ara 2026 (x, branch `x/ascii-shader`): `tools/make_glyph_atlas.gd` JetBrains Mono (`assets/fonts/`, OFL) ile
  > `rendering/ascii/glyph_atlas.png` üretir: 9 satır = 9 set (default, floor, enemy, player, hub, memory, network,
  > storage, core), her satır ölçülen mürekkebe (ink) göre koyu → açık. Rapor `glyph_atlas.txt`. Kararlar (x): tek seferlik
  > araç + PNG (çalışma zamanı üretimi değil), çok satır + ölçülü sıra. Shader uniform'ları `atlas_columns/atlas_rows/
  > glyph_row/glyph_count`. **Kutu açık:** x görüntüyü onaylayınca işaretlenir.
  > Karakter seçimi (x, 15 Ara): `match_ink` açık, hücre parlaklığına mürekkebi en yakın glif seçilir; `AsciiPost`
  > (`ascii_post.gd`) açılışta atlası ölçüp `glyph_ink` dizisini verir (`GlyphInk.cell_ink`, araçla ortak). F2 =
  > `toggle_ascii` (her sahnede). Test: `enemies/worm/worm_test.tscn` (oyuncu + Bug + Worm + ASCII, F2 ile aç).
  > x geri bildirimi (15 Ara): "ASCII şu an çok kötü" → sıra: 2.3 zoom, sonra 2.6 maske, sonra 2.8 derinlik ayarı.
- [ ] **2.2** ASCII post-process shader: hücre → parlaklık → karakter → renk. Inspector'dan hücre boyutu ve kontrast. **L** · [P] · R: Görsel · Sahip: x
- [ ] **2.3** Zoom'a bağlı ayrıntı: ASCII her zaman açık, yakınlaşınca hücre büyür (karakterler okunur), uzaklaşınca yoğun doku. Yumuşak geçiş. (9 Ara 2026: eski "uzakta normal 3D" fikri kalktı.) **M** · R: Görsel · Sahip: x
  > Kararlar (x, 15 Ara): **sürekli**, ızgara ekran merkezinden ölçeklenir (zoom sırasında kısa kayma kabul). Hücre
  > **6 px (18 m) → 14 px (6 m)**, kamera min mesafe 9 → 6 m. Yol: `camera_rig.gd` yumuşatılmış `distance`'ı her
  > karede `camera_distance` global shader parametresine yazar (`cutout_center` kalıbı), shader hücreyi oradan hesaplar.
  > Durum (15 Ara): yazıldı ve push edildi (`current_cell_size()`, uniform'lar `follow_zoom/near_*/far_*`). **x oyunda test edecek**;
  > onaylanınca kutu işaretlenir. Sonraki: 2.6 maske geçişi (kararlar yukarıda, 10 Ara), sonra 2.8 ayarı.
  > **Referans karşılaştırması (15 Ara, x'in gösterdiği ASCII MMORPG videoları, X: Ansenjeo):** bizde ekranın tamamı aynı
  > parlaklıkta glifle dolu (zemin `*`, çizgiler `@`), oyuncu kayboluyor. Referansta: (1) boş alan ve zemin **siyah/seyrek**,
  > sadece nesneler çizilir, yüksek kontrast; (2) silüetler **kenar yönüne göre glif** (`/ \ | - _ ( )`); (3) iç kısım
  > **malzemeye göre set** (UI'da "Iron #%:, Steel @%., Gold 0o." gibi) = bizim 2.6; (4) **renk doğal ve dolu** (mavi
  > cüppe, altın kenar), soluk değil; (5) hücreler **dikdörtgen** (font oranı ~0,6), glif hücreyi doldurur; (6) ateş
  > ve emissive üstünde **glow**. Bizdeki sebep: exposure 1.6 / gamma 0.75 / min_intensity 0.3 + 0.35 renk her şeyi
  > aynı griye çekiyor; kare hücrede glif hücrenin %45'i genişliğinde, küçük boyda okunmuyor.
  > Kararlar (x, 15 Ara): renk **0.8 doğal**; sıra **1) kontrast + dikdörtgen hücre → 2) yöne göre kenar glifleri →
  > 3) glow → 4) malzeme setleri (2.6)**. Adım 1 bitti (push): atlas hücresi 16×32 (glif genişliği × 1.2 em), shader
  > hücre oranını atlastan alır, `black_point 0.2 / white_point 0.9` (altı boş), `min_intensity 0.15`, exposure/gamma 1.
  > Zoom değerleri artık hücre **yüksekliği**: `far_cell 10` → `near_cell 24` (genişlik yarısı). `-- --ascii` argümanı
  > sahneyi ASCII açık başlatır (ekran görüntüsü: `--write-movie <dir>/f.png --fixed-fps 30 --quit-after N`).
  > **Sıradaki: adım 2, kenar glifleri** (derinlik + normal ile kenar yönü → `| / - \ _`).
  > **x kararı (15 Ara, adım 1 sonrası): "Olmamış."** ASCII sembolleri **çok daha fazla** olmalı: daha sık/yoğun glif,
  > nesneler glif detayıyla **belli olmalı ve detaylandırılmalı** (referanstaki karakter gibi: yüz, zırh, kenarlar
  > glif şekilleriyle okunuyor). Mevcut hal (büyük hücre, 10 glifli set, nesne içi düz dolgu) kabul edilmedi.
  > **Devralan Claude için yön (x onayıyla seçilecek, önce seçenek sun):**
  > - Daha küçük hücre / daha çok glif: `far_cell`/`near_cell` (şu an 10/24 px yükseklik) düşürülür; referansta
  >   ~720p'de ~10-16 px. Hücre küçülünce glif okunurluğu için atlas 3×3 ortalaması (`glyph_at`) gözden geçirilir.
  > - Daha uzun glif rampası: setler 10 yerine ~16-30 glif (araç ölçüp sıralıyor, `atlas_columns` büyür, shader
  >   `glyph_ink[16]` sınırı artırılmalı).
  > - Nesne içi detay: sadece parlaklık değil **normal/ışık değişimi** ve **kenar yönü** glif seçsin (adım 2), malzemeye
  >   göre set (2.6, maske geçişi). Glow (adım 3).
  > - Test: `"$GODOT" --path . res://enemies/worm/worm_test.tscn -- --ascii` (F2 aç/kapa, tekerlek zoom). Bu sahne
  >   beyaz çizgili ölçüm ızgarası; gerçek zemin için Memory bölgesi (`world/world.tscn`, y'nin #42 giydirmesi) daha iyi.
  >   Referans kareler x'te (X: Ansenjeo "ASCII MMORPG" videoları).
  > **15 Ara, x kararları ve yapılanlar (devam oturumu):** (1) Yoğunluk **ekrandaki satır sayısıyla**: `far_rows 100` →
  > `near_rows 50` (piksel değil, çözünürlükten bağımsız; eskiden ~65/27 satır). (2) **36 adımlı rampa**: araç ~90 adayı
  > ölçer, mürekkebi %0,4'ten az farklı olanı atar (`MIN_INK_STEP`, en çok `GlyphInk.MAX_GLYPHS` 64); shader mürekkebi
  > `ink_table` texture'ından okur, ikili aramayla seçer. `black_point 0.06 / white_point 1.0` (koyu zemin de soluk glif alır).
  > (3) **Asset başına set + ayar** (x: "Set + ayar"): `AsciiTag` component'i (bkz. `architecture.md`), maske = `AsciiPost`
  > altındaki `AsciiMask` SubViewport (yarım çözünürlük, HDR, oyun kamerasını `frame_pre_draw`'da kopyalar). Maske de duvar
  > deliğini (cutout) uygular. Etiketli: `player.tscn` (player seti, brightness 0.8, depth_fade 0). Önizleme:
  > `rendering/previews/ascii_memory_preview.tscn` (Memory bölgesi memory seti, manken enemy seti; `-- --ascii`).
  > **Açık:** Bug/Worm ve bölgeler y'nin sahneleri: etiketleri y ile konuşulacak. Bilinen sınır: etiketsiz bir nesne
  > etiketli birinin önündeyse maske onu bilmez (arkadaki asset'in seti kullanılır) → her şey etiketlenince kalkar.
  > Sıradaki: x oyunda test → kenar glifleri (adım 2) ve glow (adım 3).
  > **x testi (15 Ara): "güzel"**, ama uzakta daha yüksek çözünürlük, yakında net karakter, varlıklar daha iyi ayrılsın. Yapıldı:
  > zoom **4-22 m** (kamera), satırlar **36 (4 m) → 140 (18 m ve ötesi)**, varsayılan 15 m'de ~115; **etiket kenarı**: farklı
  > AsciiTag'li komşusu daha arkada olan hücre parlak dış çizgi alır (`tag_edge_strength 0.9`). Ekran altı kenarındaki
  > sahte parlak satır düzeldi (komşu örnekleri ekran içine sıkıştırılıyor; derinlik texture'ı karşı kenara sarıyordu).
  > **x (15 Ara): "assetler gerçekten ASCII'den yaratılmış hissi versin."** Kararlar (x): **malzemeye göre set**
  > (`ascii_materials.tres`, y'nin sahnelerine dokunmaz; `AsciiTag` öncelikli), **yüzeye yapışık çeşitlilik**, ölçek
  > **3-28 m, 28 → 180 satır** (22 m'de 180). Yapıldı: 6 yeni malzeme seti (metal, trim, chip, cable, glow, pickup; 15 satır),
  > sadece `default` seti elenir (elle seçilmiş setlerde eşit mürekkepli glifler çeşitlilik için kalır). `AsciiTwins` her
  > mesh'i ikizler (stilsizler siyah → eski "etiketsiz önde" sınırı kalktı). `AsciiStyle.outline`: dış çizgi sadece
  > karakter/düşmanda (zemin plakalarında ızgara çiziyordu). Çeşitlilik: hedefe `variation` (0.12) payı içindeki glifler
  > arasından dünya konumu hash'i seçer; desen ızgarası ~1 hücre, 2'nin kuvvetine yuvarlı (zoom'da kat kat değişir).
  > **Açık:** x testi; 2.7 performans (maske geçişi çizim sayısını ikiye katlar); y'nin yeni malzemeleri map'e eklenmeli.
  > **x testi (15 Ara): "çok karanlık; el ve silahlar ayrılmıyor."** Yapıldı: exposure 1.35, gamma 0.8, min_intensity 0.3,
  > glyph_gain 2.2, derinlik sönmesi 18 → 60 m (kamera 15 m'de olduğu için eskisi hep sönüyordu). Silahlar kendi seti:
  > `blade` (`' ! | / \ I`) katana'da, `wire` (`~ = + * S`) veri kablosunda; ikisi de `AsciiTag` + dış çizgi, en yakın
  > etiket oyuncunun setini ezer. Set sınırı 15 → 31 (`SET_STEP 1/32`). Stiller artık dosya: `rendering/ascii/styles/`
  > (player, enemy, blade, wire); **4.11 envanter silahı gösterirken aynı stil dosyasını kullanmalı** (x: envanterde
  > silahlar iyi görünsün). Oyuncu brightness 0.6, kapalı bit 0.5 (parlaklık artınca tavana vuruyordu).
  > **x (15 Ara): "parlaklık iyi; kılıç/kablo yeterince ayrılmıyor; çok silah ve kıyafet gelecek."** x kararı: dördü
  > birden: **stil rengi, koyu boşluk halkası, çakışmayan glif aileleri, glif kalınlığı.** Yapı değişti: maske artık
  > sadece stil numarası (`id/256`), `AsciiTwins` stilleri numaralar ve `style_table`'a yazar (set, parlaklık, sönme,
  > bayraklar, renk, karışım, kalınlık). Kalınlık = faux bold (glif sağa/sola kaydırılıp en parlağı). Yeni setler: armor,
  > cloth (kıyafetler için hazır, stil dosyası kıyafet gelince). Stiller: blade altın + bold 0.6 + gap, wire cyan + bold
  > 0.4 + gap, enemy kırmızı 0.5 + gap, player sahne rengi + outline.
  > **x (15 Ara): "demek istediğim bu değildi"**: şekil karakterlerden oluşsun, el belli olsun, renkle derinlik,
  > silah çevresindeki karaltı ince olsun. Kararlar (x): şekil = **kenar yönü glifleri + envanterde elle ASCII çizim**;
  > renk derinlik = **hibrit** (uzaklık rengi + parlaklık rampası + yükseklik); el = **kendi stili**. Yapıldı: `gap` artık
  > hücreyi %45 karartır (`gap_strength`), outline'lı stillere (el, gövde) dokunmaz. El: `AsciiTag.hand_style` +
  > `hand_bone_prefixes`; maske shader'ı vertex'te `BONE_INDICES/WEIGHTS` ile el kemiği ağırlığı > 0.5 ise el stilini yazar
  > (`styles/hand.tres`, set `hand` `n m M`, ten rengi). Renk derinlik: `far_colour` (18-45 m), `near_saturation_boost`,
  > `shadow/light_colour` rampası ve `low_colour` yükseklik (ikisi parlaklığı korur, `hue_only`). Kenar yönü: `edges` satırı
  > (` -|/\`, sıralanmaz), komşulardan hangilerinin dışarıda olduğuna göre `- | / \` (`direction_glyphs`, `edge_row 20`).
  > Envanter önizlemesi için `AsciiTwins` sadece kendi viewport'unu ikizler, `use_cutout`, materyal `resource_local_to_scene`.
  > **15 Ara (x, takedown sonrası):** "takedown'da kötü görünüyor, sınırları genişletelim, ama yakında glifler okunur kalsın."
  > Ölçek **3-28 m, 64 → 260 satır** (eskiden 28 → 180, 22 m). Takedown yakın çekiminde (4,5-5 m) ~40 yerine ~80 satır;
  > 3 m'de 720p'de glifler hâlâ seçiliyor. Shader `hint_range` tavanı 240 → 320. 1080p ASCII açık 82 fps (`perf_probe`).
- [ ] **2.4** Bozulma (corruption) efekti: tamir edilmemiş bölgede glitch, tamirden sonra temiz görünüm. **M** · Sahip: x
- [ ] **2.5** VFX: sembol parçacıkları (vuruş), ölümde sembollere dağılma, pickup parıltısı. **M** · R: Görsel · Sahip: x
  > İstek (x, 11 Ara): ölüm biraz "kanlı" olsun ama konsepte uygun: öneri **veri kanı**, kırmızı/magenta bozuk glifler (`# % & @`) fışkırır, yerde kısa süre kalan glif lekeleri. Detay 2.5'te x ile.
  > **İstek (x, 17 Ara 2026):** kan daha fazla olsun, renkleri açık kırmızı, düşmana göre değişen palet olabilir.
  > **17 Ara (Claude, `x/blood`): Yapıldı**, x'in oyunda denemesi bekleniyor. `BloodPalette` + `palettes.tres`: Bug ve
  > varsayılan açık kırmızı, Worm mercan kırmızısı (×1,25 damla), Virus pembe-kırmızı (×1,5). Daha fazla kan: vuruş gücü
  > 2,4 → 3,2, öldürme 5 → 7, patlama yağmuru 4 → 6, damla 40 → 56, leke/güç 4 → 6 (daha büyük), parçaların %65'i kan,
  > havuz 1,1 → 1,5 m. Virus'ün son parçalanması kansız kaldı (önceki karar). Test `test_blood_palette.gd` (12).
- [ ] **2.6** Malzeme/düşman/bölgeye özel karakter setleri (mask pass): zemin dokusu, düşman "bozuk" seti, bölge setleri. 9 Ara 2026: renk soluklaştığı için artık çekirdek özellik, kesilmez. **L** · Sahip: x
  > 10 Ara 2026 kararı (x): **maske geçişi.** İkinci kamera her modeli düz bir kimlik rengiyle hücre çözünürlüğünde (~200×112) bir SubViewport'a çizer; ASCII shader hücrenin kimliğine göre seti seçer. Renk tonuna göre seçim reddedildi (ışık/bölge renkleri karıştırır).
  > 10 Ara 2026 (x, harita önizlemesi sonrası): her model (oyuncu, Bug, Worm, Helper, Guide, boss) kendi ASCII karakterleriyle çizilir, modeller glif şeklinden ayırt edilir.
- [ ] **2.7** Performans kontrolü: shader + ışık ile M1'de FPS. **S** · R: Build · Sahip: x
  > **16 Ara gece ölçüm (Claude, branch `x/perf`; araç `tools/perf_probe.gd`, pencereli, vsync kapalı, `game/game.tscn`):**
  > | Renderer, çözünürlük | ASCII açık | ASCII kapalı |
  > |---|---|---|
  > | Forward+ 1280×720 | 72 fps (13,9 ms) | 145 fps |
  > | Forward+ 1920×1080 | **48 fps (20,9 ms)** | 89 fps |
  > | Mobile 1920×1080 | **81 fps (12,4 ms)** | 169 fps |
  > Ayrıştırma (Forward+ 1080p): maske geçişi ~1 ms; ekranı ve derinliği bir kez okuyan **boş** shader bile ~6,5 ms
  > (Forward+'ın screen texture kopyası); ASCII hesabının kendisi ~3,5 ms. Bold'suz stillerde 18 atlas okumasını atlamak
  > ölçülebilir kazanç vermedi (geri alındı). İlk karede ~150 ms sıçrama (shader derleme). Draw call 35, VRAM 98-175 MB.
  > **x'e karar:** (a) **renderer'ı Mobile yap** (önerim: ASCII her şeyi örttüğü için Forward+'a özgü SDFGI/SSR/hacimsel sis
  > zaten görünmüyor; +%70 fps; x görüntüyü bir kez karşılaştırmalı), (b) Forward+ kalsın, hedef 720p/900p,
  > (c) ASCII'yi SubViewport + canvas shader'a taşı (kopya kalkar, derinlik ayrıca lazım, büyük iş).
- [ ] **2.8** Derinlik ve parlaklık: ASCII görüntüye derinlik hissi (depth buffer: uzak yüzeyler daha sönük/seyrek glif, yakın kenarlar belirgin) ve genel ASCII parlaklığının ayarı. Inspector'dan ayarlanır. **M** · R: Görsel · Sahip: x
  > 10 Ara 2026 (x, harita önizlemesi sonrası): şu anki görüntü düz ve sönük.
  > 11 Ara 2026: `rendering/ascii/ascii_post.gdshader` (derinlik kenarı, derinlikle sönme, 5 px hücre, exposure/gamma) main'de (#19). Önizleme: `rendering/previews/character_lineup.tscn` (E = ASCII aç/kapa), `rendering/previews/ascii_map_preview.tscn`. **Açık:** x görüntüyü onaylayınca kutu işaretlenir.
