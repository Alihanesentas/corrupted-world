---
paths:
  - "pres/**"
---

# Sunum dosyası kuralları

Önemli bir sistem ya da algoritma çalışır hale gelince **aynı branch'te** sunum dosyası hazırlanır.
Dosya yoksa görev bitmiş sayılmaz. Panoda `[P]` etiketli süreçler bunu gerektirir.

1. Klasör: `pres/NN-konu/` (NN = `pres/README.md`'deki bir sonraki numara).
2. `index.html`: tek dosya, dış bağımlılık yok, tarayıcıda açılır, slayt düzeninde, Türkçe.
   - Problem: bu sistem neyi çözüyor?
   - Nasıl çalışıyor: inline SVG diyagram + adım adım akış
   - Önemli kod parçaları ve dosya yolları
   - Inspector'dan ayarlanan değerler ve etkileri
   - Demoda nasıl gösterilir?
   - Hocanın sorabileceği 3-5 soru ve kısa cevapları
3. Artifact aracın varsa (claude-artifacts) sayfayı artifact olarak da yayınla.
4. `pres/README.md` indeksine satır ekle: numara, konu, sahip, dosya, artifact linki.
5. Görsel gerekiyorsa SVG kullan. PNG/JPG koyma (repo ve context şişer).
