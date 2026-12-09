# System of a Down — ekip kuralları

Bu dosya projede çalışan **her Claude agent'ı için bağlayıcıdır** (x'in ve y'nin agent'ları).
Buradaki kurallara her oturumda, her görevde uy. Bir kural görevle çelişirse kuralı uygula
ve insana çelişkiyi söyle.

## Proje
- Ders projesi (CSE 4213 Game Programming, **3D track**). Godot hoca onaylı.
- Motor: **Godot 4.7.2 stable**, GDScript. İki kişi, tek proje.
- Oyun: ASCII görünümlü 3D aksiyon-RPG. Oyuncu samuray bir tamir programı.
  Ayrıntı: `docs/design.md`, teknik: `docs/technical-plan.md`.
- Notlandırma: `.claude/rubric.md` (her özellik buna göre önceliklenir).
- Mimari sözleşmeler: `.claude/architecture.md` (klasörler, layer'lar, sinyaller).
- Süreç planı ve görev panosu: `.claude/tasks.md` (sıralı aşamalar, sahiplik orada).

## Kişiler
- **x** = repo sahibi. **y** = ekip arkadaşı.
- Hangi insanla çalıştığını bilmiyorsan oturum başında sor ("x mi y misin?").
- Sadece o kişinin görevlerini al. Başkasının görevine dokunman gerekiyorsa önce sor.

## Git akışı
1. **İşe başlamadan önce senkronize ol:**
   `git fetch origin` → `git checkout main` → `git pull --ff-only` →
   `git log --oneline -15` ile yeni gelen değişikliklere bak, `.claude/tasks.md`'yi tekrar oku.
   Önemli bir değişiklik varsa (yeni sinyal, layer, sahne sahipliği) insana kısaca özetle.
2. **Her görev ayrı branch:** `x/<kisa-konu>` veya `y/<kisa-konu>` (ör. `y/bug-perception`).
3. **Orta ölçekli her iş parçasından sonra commit + push et, sormadan.**
   Commit mesajları İngilizce, emir kipinde ve anlamlı olsun (`Add vision cone to Perception`).
   Git geçmişi notlandırılıyor: "wip", "fix" gibi boş mesaj yok.
4. Commit'ten önce Godot'yu headless açıp hata olmadığını kontrol et:
   `"$GODOT" --headless --path . --quit 2>&1 | grep -iE "error|parse" || echo OK`
   - x: `GODOT=~/Downloads/Godot.app/Contents/MacOS/Godot`
   - y: kendi yolunu buraya ekle.
5. Görev bitince `gh pr create` ile main'e PR aç. **Main'e merge'ü insan yapar**,
   oyunu Godot'da test ettikten sonra. Agent main'e doğrudan push etmez.
6. Biten görevin kutusunu `.claude/tasks.md`'de aynı branch'te işaretle.

## Dosya sahipliği (çakışmayı önlemek için)
- Her `.tscn` sahnesinin tek sahibi var (`.claude/tasks.md`'de yazar). Başkasının sahnesini
  açıp kaydetme, gerekiyorsa sahibine sor ya da kendi sahnende instance et.
- `project.godot` (input map, autoload, layer isimleri): değiştirirsen commit mesajında belirt.
- `autoload/events.gd`: sadece **ekleme** yapılır, mevcut sinyal adı/imzası değiştirilmez.

## Kod kuralları (rubrik bunları puanlıyor)
- Küçük, tek işi olan component'ler. God class yok.
- Ayarlanabilir her değer `@export` ile Inspector'da. Düşman/skill/stat verileri `Resource`
  (`.tres`) dosyalarında (Unity'deki ScriptableObject karşılığı).
- Sistemler arası iletişim sinyallerle (`Events` autoload veya node sinyalleri).
  Her karede `get_node`/`find_child` araması yok, referansları `@onready` ile al.
- HUD her karede değil, sinyal geldiğinde güncellenir.
- Tuşlar asla kodda sabit değil, hep Input Map action'ları.
- Godot'nun ürettiği `.uid` ve `.import` dosyaları commit edilir. `.godot/` klasörü edilmez.
- Ölçüler `docs/level-metrics.md`'ye uyar.

## Öğrenerek geliştirme (zorunlu)
Rubrik: "Gameplay code, especially NPC and AI logic, must be written by you" ve demoda
açıklanamayan özellik 0 puan. Bu yüzden:
- Kodu küçük adımlarla yaz. Her adımdan sonra insana **ne yaptığını ve neden** 3-6 cümleyle
  anlat (Türkçe). Kod içi yorumlar kısa ve İngilizce.
- AI, state machine, algılama ve boss davranışında **tasarım kararını insana sor**
  (hangi state'ler, geçiş koşulları, değerler). Seçenek öner, kararı insan versin.
- Hazır kit/şablon kopyalama yok. Üçüncü parti sadece art, ses ve font (lisansı kontrol edilmiş).

## Sunum dosyaları (zorunlu, her önemli sistemden sonra)
Önemli bir sistem ya da algoritma çalışır hale gelince (ör. state machine, algılama, navmesh,
alarm yayılımı, boss adaptasyonu, ASCII shader, kamera, combo/input buffer, hitbox,
event bus, progression, game state) **aynı branch'te** onun sunum dosyasını hazırla:

1. Klasör: `pres/NN-konu/` (NN sıra numarası, `pres/README.md`'deki bir sonraki numara).
2. `pres/NN-konu/index.html`: tek dosya, dış bağımlılık yok, tarayıcıda açılır, slayt düzeninde.
   Dil Türkçe. İçerik:
   - Problem: bu sistem neyi çözüyor?
   - Nasıl çalışıyor: basit diyagram (inline SVG) ve adım adım akış.
   - Önemli kod parçaları ve dosya yolları (`ai/perception.gd` gibi).
   - Inspector'dan ayarlanan değerler ve etkileri.
   - Demoda nasıl gösterilir?
   - Hocanın sorabileceği 3-5 soru ve kısa cevapları.
3. Artifact yayınlama aracın varsa (claude-artifacts) sayfayı artifact olarak da yayınla,
   linki indekse yaz. Yoksa sadece repo dosyası yeterli.
4. `pres/README.md` indeksine satır ekle: numara, konu, sahibi (x/y), dosya, artifact linki.
5. Sunum dosyası yoksa görev bitmiş sayılmaz.

## Asset kuralları
- Az ve basit: low-poly, yüksek kontrast (ASCII filtresi detayı yutar).
- Her üçüncü parti asset için `assets/CREDITS.md`'ye satır: isim, yazar, lisans, link.
- Claude ile üretilen asset'ler (prosedürel mesh, shader, ses) de CREDITS'e "own/generated" diye girer.
- Makine hafif: M1 8 GB. Büyük paket indirme, sadece kullanılan dosyaları ekle.
