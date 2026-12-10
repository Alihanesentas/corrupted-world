---
paths:
  - "assets/**"
  - "audio/**"
---

# Asset kuralları

- Az ve basit: low-poly, yüksek kontrast (ASCII filtresi detayı yutar). Ölçek `docs/level-metrics.md`.
- Tercih glTF (`.glb`). Paketin tamamını değil, sadece kullanılan dosyaları ekle (disk ve repo dolu).
- Her üçüncü parti asset için `assets/CREDITS.md`'ye satır: isim, yazar, lisans, link, kullanım yeri.
- Claude ile üretilen asset'ler (prosedürel mesh, shader, ses) de CREDITS'e "own/generated" diye girer.
- Lisansı belirsiz asset ekleme. CC0 veya CC-BY tercih.

## Import hattı (karakter modelleri)
1. Model `assets/models/<kaynak>/` altına, yanına `LICENSE.txt`. Godot'nun çıkardığı texture ve `.import` dosyaları da commit edilir.
2. İçe aktarılan sahne **asla düzenlenmez**. Onu saran bir `<isim>_model.tscn` yapılır (ör. `player/samurai_model.tscn`):
   - `ModelVisuals` (`components/model_visuals.gd`): gereksiz mesh'leri gizler, palet texture'ını değiştirir, yürüme/koşma animasyonlarını döngüye alır.
   - Ek parçalar (katana, kask süsü) `BoneAttachment3D` + `use_external_skeleton` ile kemiğe bağlanır.
   - Ölçek model instance'ının `scale`'inde, `docs/level-metrics.md`'ye göre.
3. Renk değişimi `tools/` altındaki script'lerle yapılır (ör. `tools/recolor_samurai.gd`), sonuç CREDITS'e "own/generated" girer.
4. Görsel ve ölçek kontrolü: `"$GODOT" --path . --script tools/render_preview.gd -- res://<sahne>.tscn <çıktı.png> Idle,Running_A`
   (kısa süre pencere açar, model boyunu yazdırır).
