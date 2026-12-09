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
