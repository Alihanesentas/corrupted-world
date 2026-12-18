# Öğretici tasarım: CS dersleri, terminal görevleri, tekrar eden görevler

17 Ara 2026, x'in isteği: "bilgisayar repair kısmında terminal üzerinden bir şeyler yapalım, genel CS
derslerinde öğretilen birçok şeyi oyuna gömelim ve öğretici olsun". Bu belge araştırma ve öneridir.
**Kararlar verildi (x, 17 Ara 2026):** görevler ve kararlar `.claude/stages/12-ogretici.md`'de. Özet §9.
Bu belgenin geri kalanı araştırma ve gerekçedir.

## 1. Tasarım ilkeleri
1. **Kavram mekaniğin kendisi.** Kapı, oyuncu gerçekten bir full adder kurduğu için açılır; ayrı bir
   bilgi yarışması yoktur. Bilgi testine dönen bulmaca, oyunu durdurup ders veriyor gibi hissettirir.
2. **Önce göster, sonra iste.** Her kavram önce kolay bir yerde görülür (Hub ilk kapı, `man` sayfası),
   zor hâli sonra gelir (Storage). Takılan oyuncu 2 yanlıştan sonra daha açık ipucu alır.
3. **Çözünce adını koy.** Çözülünce tek satır: "You just built a full adder: this is how a CPU adds."
   Oyuncu ne öğrendiğini bilir; demoda da bu satır anlatıyı taşır.
4. **Gerçek araç, küçük doz.** Komutlar gerçek Unix komutlarıdır (`ps`, `kill`, `ping`, `chmod`),
   ama her görev 3-4 komutla biter. Hedef oynanış 5-10 dk (`docs/level-metrics.md`); her görev 1-3 dk.
5. **Bölgenin teması dersi seçer.** Memory = bellek ve process, Network = ağ, Storage = dosya sistemi
   ve donanım, Core = mantık ve güvenlik. Oyuncu bölgeyi tamir ederken o bölgenin dersini görür.

Benzer türdeki oyunlarda (devre kurma, sahte terminal, assembly bulmacası) yaygın olan mekanikler
fikir için incelendi; kopya yok, kendi kurallarımız ve kendi içeriğimiz yazılır.

## 2. CS ders konuları → oyun eşlemesi
Konu listesi ACM/IEEE CS2023 bilgi alanlarından alındı (https://csed.acm.org/knowledge-areas/).
"Öneri" sütunu ilk öneriydi; x'in kararıyla **her satır ayrı bir bölüm oldu** (aşama 12, 12.2-12.15).

| Bilgi alanı (CS2023) | Ders konusu | Oyundaki görev | Yer | Biçim | Boyut | Öneri |
|---|---|---|---|---|---|---|
| Architecture (AR) | Mantık kapıları, doğruluk tablosu | Hub ilk kapı, Core kapı mantığı | Hub, Core | Devre paneli | S + S | **Karar verildi** |
| Architecture (AR) | İkili toplama, elde, ALU | Storage toplayıcı kilidi | Storage | Devre paneli | M | **Karar verildi** |
| AR / Math (MSF) | Binary, hex, basamak değeri | Memory bit plakaları | Memory | Dünyada plaka | M | **Karar verildi** |
| Operating Systems (OS) | Process, PID, sinyal | Memory tamiri: `ps` ile virüs process'ini bul, `kill -9 <pid>` | Memory terminali | Shell | S | Çekirdek |
| Networking (NC) | IP, ping, hop, yönlendirme | Network tamiri: `ping` başarısız, `traceroute` ile kopuk hop'u bul, `route add` | Network terminali | Shell | S-M | Çekirdek |
| Systems (SF) / OS | Dosya sistemi, yol, izin | Storage tamiri: `ls -l`, `cd`, `cat`, `chmod +x repair.sh`, `./repair.sh` | Storage terminali | Shell | S | Çekirdek |
| Security (SEC) | Hash ve bütünlük | Geri Dönüşüm Kutusu: 3 gerçek dosyanın `sha256sum`'u imza listesiyle eşleşir, sahte dosyanınki eşleşmez | Recycle bin (y) | Shell | S | Ek (y onayı) |
| Algorithms (AL) | İkili arama | Bozuk sektörü bul: terminal "higher/lower" der, 7 denemede bulunmalı (log2 128) | Storage yan köşe | Shell | S | Ek |
| Algorithms (AL) | Sıralama, parçalanma | "Defrag": dağınık dosya bloklarını (itilebilir kutu) sıraya koy | Storage | Dünyada kutu | M | Ek [K] |
| Data Mgmt (DM) | SQL sorgusu | Arşiv terminali: `SELECT time FROM logins WHERE user='virus'` ile virüsün giriş zamanını bul | Storage / Hub | Shell | M | Ek [K] |
| Prog. Languages (FPL) | Regex, otomat | Log terminalinde `grep -E` ile virüs izini filtrele | Core önü | Shell | S | Ek [K] |
| Parallel (PDC) | Deadlock | İki process birbirini bekliyor; kilit sırasını değiştirip çöz | Network olayı | Panel | M | Ek [K] |
| SDF | Stack (LIFO), pointer | Memory pointer zinciri (`*(*0x10)`) ya da stack'ten doğru sırada çıkar | Memory yan görev | Dünyada + shell | M | Ek [K] |

## 3. Terminal tasarımı (öneri)
- **Sahte shell:** gerçek dosya sistemi yok, kendi küçük komut yorumlayıcımız. Her terminal bir
  `TerminalScenario` Resource (.tres): sanal dosyalar, process listesi, ağ hop'ları, hedef komutlar,
  ipuçları, `man` sayfaları. Rubrik "veri Resource'ta" kriterine uyar; yeni görev kod değil veri ekler.
- **Komut seti (küçük):** `help`, `man`, `ls`, `cd`, `cat`, `ps`, `kill`, `ping`, `traceroute`,
  `route`, `chmod`, `./<dosya>`, `sha256sum`, `clear`, `exit`, `circuit` (devre panelini açar).
  Tab ile tamamlama, ↑ ile geçmiş; bilinmeyen komutta "command not found" ve en yakın komut önerisi.
- **Devre paneli aynı terminalin bir modu:** 7.8 motoru hem shell'i hem devreyi çizer, tek panel.
- **Açıkken oyun durur** (karar 7a), bu yüzden klavyeyle yazmak WASD ile çakışmaz.
- **Tamir terminaliyle ilişki:** y'nin `RepairTerminal`'i (7 sn basılı tutma) bölgeyi tamir eder.
  Öneri: basılı tutmanın önüne kısa bir shell görevi gelir; görev bitince "repair" komutu basılı
  tutmayı başlatır. y'nin sahnesine dokunduğu için y'nin onayı gerekir.

## 4. Tekrar eden görevler ve geri dönüş (öneri)
Bölgeler tek seferlik kalmasın:
1. **Sistem olayları:** her yeni tamirden sonra virüs **en eski tamir edilen** bölgede bir olay başlatır
   (bölge sırası serbest olduğu için tablo bölgeye göre): Memory'de memory leak (`top`, `kill`), Network'te
   paket kaybı (`ping`, `route`), Storage'da disk dolu (`du`, `rm`). Olay sırasında o bölgede 1-2 düşman
   yeniden doğar; ödül XP. Guide oku ve harita ekranı olayı gösterir. Bu, `docs/map-layout.md`'deki açık
   soruyu da cevaplar: zorluk her tamirle biraz artar, hangi sırayla oynanırsa oynansın.
2. **Bilgi anahtarlı geri dönüş:** bir bölgedeki kilit, başka bölgede öğrenilen bilgiyle açılır. Örnek:
   Memory'deki bir dolap `chmod` ister (Storage'da öğrenilir), Network'teki bir router hex adres ister
   (Memory'de öğrenilir). Oyuncu sonradan dönüp açar; ödül XP ya da kestirme.
3. **Tekrar oynanabilen terminaller:** tamir edilmiş bölgenin terminali "admin konsolu" olur; olay
   geldiğinde tekrar kullanılır.

## 5. Harita (genel bakış)
Bugünkü harita: ~150 × 150 m; Hub, 3 bölge (her biri ~40 × 40 m), 3 gizli oda (karantina, ölü bağlantı,
Geri Dönüşüm Kutusu) ve Core arenası. Hedef oynanış 5-10 dk şimdiden zorlanıyor.
- Önerilen görevlerin hepsi **mevcut alanlara** sığıyor: her bölgenin terminali ve boş köşeleri, gizli
  odalar ve Hub.
- Yeni bir bölge (ör. CPU/Cache ya da veritabanı arşivi) en az L iş: yeni sahne, giydirme, navmesh bake,
  düşman yerleşimi; dünya y'nin alanı. Teslime kadar riskli.
- Küçük seçenek: Hub'a 10 × 10 m bir "man odası" (Kernel kütüphanesi): öğrenilen kavramların duvar
  plakaları ve oyun sonu "öğrenilenler". S-M, Hub sahnesi y'nin.

## 6. Asset
**Karar 7 değişti (x, 17 Ara 2026):** bölümlere uyan dış asset serbest (seçenek b). Şartlar: CC0 ya da
OFL gibi projeye uygun açık lisans, sadece kullanılan dosyalar repoya girer, her dosya `assets/CREDITS.md`'de
satır alır. Disk dar olduğu için paketin tamamı değil, sadece aşağıdaki rollerin dosyaları girer (toplam hedef < 500 KB).

**Neden sadece ses:** kamera yüksek ve ASCII filtresi her zaman açık; ince model ve doku detayı okunmuyor.
Devre paneli ve terminal ekran üstü ASCII arayüz, yazı JetBrains Mono (OFL, projede var). Bölümlerin
dünyadaki nesneleri (bit plakaları, sunucu rafları) mevcut kendi primitive prop'larımızla yapılır. Yani
14 bölümün asıl eksiği arayüz ve bilgisayar sesi.

**İki ses takımı (x, 17 Ara 2026: "ikisini de deneyelim"):** aynı 8 rol iki klasörde durur, oyunda
karşılaştırılıp biri seçilir.
- `audio/sfx/ui/gen/`: kendi aracımızla üretilen takım (`tools/make_ui_sfx.gd`, `tools/music/ui_voices.gd`),
  11 dosya, toplam ~100 KB. Hazır.
- `audio/sfx/ui/kenney/`: Kenney'nin CC0 karşılıkları, aynı dosya adlarıyla. Bu ortamdan kenney.nl açılmadığı
  için x paketleri kendi bilgisayarından ekleyince gelir. Eşleme listesi o klasörün `README.md`'sinde.
- Seçim: `audio/ui_sfx.gd` (`UiSfx.play(&"ok")`). `DEFAULT_SET` ya da oyun içinde `UiSfx.use_set(&"kenney")`.
  Kenney klasöründe olmayan rol kendi sesimizle çalar, yarım takım da denenebilir.

| Rol | Olay | Bölümler | Kenney karşılığı (planlanan) |
|---|---|---|---|
| `key` (3 varyant) | tuş tıkı, yazarken | hepsi | Interface Sounds `click_001-003` |
| `ok` | komut kabul, test geçti | hepsi | Interface Sounds `confirmation_001` |
| `error` | yanlış komut, test kaldı | hepsi | Interface Sounds `error_001` |
| `open` / `close` | terminal ve panel aç/kapa | hepsi | Interface Sounds `open_001` / `close_001` |
| `toggle` (2 varyant) | kapı slotu, bit plakası | 01-04 | Interface Sounds `toggle_001`, `switch_001` |
| `ping` | paket, ping | 06, 13 | Digital Audio `pepSound1` |
| `glitch` | bozuk veri, hash uyuşmazlığı, deadlock | 08, 13, olaylar | Interface Sounds `glitch_001` |

Sonra gerekirse: disk/process sesi (05, 07, 14; Sci-Fi Sounds `computerNoise_000`) ve sistem olayı alarmı
(12.16; şimdilik kendi `bug_alert` sesimiz). Kenney paketlerinin lisansı CC0 1.0; kredi zorunlu değil, yine de
CREDITS'e yazılır. Dosya adları paket açılınca kontrol edilir. Terminal motoru (12.1) seslere bağlı değil.

## 7. Kapsam ve teslim riski
Teslim tahmini 22-23 Ara 2026; bugün 17 Ara. x'in açık işleri: 8.1-8.4 (oyun döngüsü, HUD, menüler),
aşama 2 shader (0/8), aşama 4'ün kalanı, 1.7 Storage, skill 4-5 ve HUD, harita ekranı, ışık ve kan PR'ları,
11.x teslim işleri. Kararlı 4 bulmaca bile ~2 gün (L + M + S + S). Önerilen çekirdek: terminal motoru,
4 bulmaca, bölge başına 1 kısa shell tamir görevi, 1 sistem olayı. Gerisi `[K]`.

Rubrik açısından: bulmacalar Level (10), Fizik (8) ve UI (7) puanına katkı yapar ama AI (25), oyuncu
(15) ve core loop (10) yerine geçmez. "Demoda açıklanamayan özellik 0 puan": motoru x'in anlatabilmesi
gerekir; kod küçük adımlarla, her adımda açıklamayla yazılır.

## 8. Açık sorular (x seçer; önerilen hep a)
1. **Terminal etkileşimi:** a) komut yazılan sahte shell, küçük komut seti, Tab ve ↑ · b) menüden komut seçme · c) sadece devre paneli
2. **Tamir terminali:** a) 7 sn basılı tutmanın önüne kısa shell görevi (y'nin onayıyla) · b) basılı tutma aynen kalır, shell görevleri ayrı terminallerde · c) değişiklik yok
3. **CS konuları:** a) çekirdek: OS process, ağ, dosya sistemi + kararlı 4 bulmaca; ekler `[K]` · b) tablodaki her şey · c) sadece kararlı 4 bulmaca
4. **Tekrar eden görevler:** a) sistem olayları + bilgi anahtarlı geri dönüş, isteğe bağlı, ödül XP · b) sadece sistem olayları · c) yok
5. **Harita:** a) genişletme yok, içerik mevcut alanlara · b) Hub'a küçük "man odası" (y'nin onayıyla) · c) yeni bölge
6. **Öğretme:** a) `man` + kademeli ipucu + çözünce tek satır + Victory ekranında "öğrenilenler" listesi · b) a ama Victory listesi yok
7. **Asset:** a) dış asset yok, terminal sesleri `make_sfx.gd` ile · b) CC0 dış ses paketinden seçilen dosyalar
8. **Terminal metin dili:** a) İngilizce (komutlar gerçek ve İngilizce, HUD da İngilizce) · b) `man` ve ipuçları Türkçe
9. **Kapsam:** a) çekirdek teslime, 1 sistem olayı, ekler `[K]` · b) hepsi teslime

## 9. Verilen kararlar (x, 17 Ara 2026)
- **3:** x her CS konusunu ayrı bölüm olarak istedi: tablodaki her satır bir bölüm (14 bölüm, 12.2-12.15).
- **1, 2, 4, 5, 6, 7, 8:** x "diğerleri senin kararın" dedi; önerilen a seçildi.
- **5 ile 3 birlikte:** harita genişletmesi yine yok. 14 bölümün hepsi mevcut alanlara sığıyor: Hub 1,
  Memory 3, Network 2, Storage 5, Geri Dönüşüm Kutusu 1, Hub → Core koridoru 1, Core 1. Storage en kalabalık
  bölge ama en büyük labirent de orası. Bir bölüm sığmazsa yedek: Hub'a küçük "man odası" (seçenek 5b).
- **9 ile 3 birlikte:** "ekler kesilebilir" artık geçerli değil, bütün bölümler planda. Yerine öncelik sırası
  ve kesme sırası kondu (aşama 12'nin sonunda). Toplam ~28 boyut puanı, tek kişiyle ~6-7 iş günü; teslim
  22-23 Ara olduğu için x'in diğer işleriyle hepsi yetişmeyebilir.
- **7 sonradan değişti:** x "yeni CS bulmacalarında asset çekebilirsin" dedi; dış CC0 asset serbest (§6, görev 12.18).
