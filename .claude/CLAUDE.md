# System of a Down — ekip kuralları

Bu dosya projede çalışan **her Claude agent'ı için bağlayıcıdır** (x'in ve y'nin agent'ları).
`.claude/rules/` altındaki kurallar ilgili dosyalara dokunulunca otomatik yüklenir, onlar da bağlayıcıdır.

## Proje
Ders projesi (CSE 4213, **3D track**), Godot 4.7.2 + GDScript, iki kişi tek proje. ASCII görünümlü
3D aksiyon-RPG, oyuncu samuray bir tamir programı. İhtiyaç olunca oku, hepsini her seferinde okuma:
- Görev panosu: `.claude/tasks.md` (indeks) → aktif aşama: `.claude/stages/NN-*.md`
- Rubrik: `.claude/rubric.md` · Ortak isimler/klasörler: `.claude/architecture.md`
- Tasarım: `docs/design.md` · Ölçüler: `docs/level-metrics.md`

## Kişiler
**x** = repo sahibi, **y** = ekip arkadaşı. Kiminle çalıştığını bilmiyorsan oturum başında sor.
Sadece o kişinin görevlerini al. Başkasının görevine dokunman gerekiyorsa önce sor.

## Git akışı
1. **İşe başlamadan önce:** `.claude/scripts/sync.sh` çalıştır. main'de yeni commit varsa
   `git checkout main && git pull --ff-only`. Önemli bir değişiklik varsa (yeni sinyal, layer,
   sahne sahipliği) insana kısaca özetle.
2. **Her görev ayrı branch:** `x/<kisa-konu>` veya `y/<kisa-konu>`.
3. **Orta ölçekli her iş parçasından sonra commit + push et, sormadan.** Commit mesajları
   İngilizce, emir kipinde ve anlamlı (git geçmişi notlanıyor; "wip" ya da "fix" yok).
4. Commit'ten önce `.claude/scripts/check.sh` → `OK` dönmeli.
5. Görev bitince `gh pr create`. **Main'e merge'ü insan yapar**, Godot'da test ettikten sonra.
   Agent main'e push etmez.
6. Biten süreci aşama dosyasında işaretle, `tasks.md`'deki sayacı güncelle.

## Öğrenerek geliştirme (zorunlu)
Rubrik: "NPC and AI logic must be written by you". Demoda açıklanamayan özellik 0 puan.
- Kodu küçük adımlarla yaz. Her adımdan sonra insana **ne yaptığını ve neden** 3-6 cümleyle
  Türkçe anlat.
- AI, state machine, algılama ve boss davranışında **tasarım kararını insana sor**: seçenek öner,
  kararı insan versin.
- Hazır kit/şablon kopyalama yok. Üçüncü parti sadece art, ses ve font (lisans kontrollü,
  `assets/CREDITS.md`'ye satır).
- `[P]` etiketli süreç bitince `pres/` sunum dosyası hazırlanır (kurallar: `.claude/rules/presentation.md`).
  Sunum dosyası yoksa süreç bitmiş sayılmaz.

## Context ve kaynak tasarrufu
- Makine M1 8 GB, disk dolu: büyük paket indirme, sadece kullanılan asset dosyalarını ekle.
- Uzun çıktıları kısalt: `| tail`, `| head`, `grep`. Büyük dosyayı baştan sona okuma.
- Ders rubriği PDF'ini okuma, özeti `.claude/rubric.md`.
- Binary asset'leri (model, ses, texture) okumaya çalışma. Görsel kontrol için ekran görüntüsü
  ancak insan isterse.
