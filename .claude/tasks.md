# Süreç planı ve görev panosu

Geliştirme **sıralı aşamalarla** ilerliyor (divide and conquer). Bir aşamanın çekirdeği
bitmeden sonrakine geçilmez. Her aşamanın içindeki süreçler x ve y arasında bölünür.
**Sahip** alanı `?` olan süreç henüz atanmadı. Atama yapılınca buraya `x` veya `y` yazılır.

Teslim tarihi kesin değil (tahminen 1-2 hafta, başlangıç 9 Aralık 2026). Tarih netleşince
aşamalara gün ver.

**Etiketler**
- Boyut: **S** ≈ 1-2 saat, **M** ≈ yarım gün, **L** ≈ 1 gün ve üstü (Claude ile)
- **[P]** = bitince `pres/` sunum dosyası gerekir (bkz. `.claude/CLAUDE.md`)
- **[K]** = zaman yetmezse kesilebilir
- **R:** = karşıladığı rubrik kriteri (bkz. `.claude/rubric.md`)

Her süreç bitince: commit + push, gerekiyorsa sunum dosyası, PR, kutuyu işaretle.

---

## Aşama 0 — Kurulum
Herkesin aynı temelde çalışması için. Kısa ama her şey buna bağlı.

- [x] **0.1** Godot proje iskeleti: klasör yapısı, renderer seçimi (Forward+ ve M1'de performans kontrolü), `.gitignore`. **S** · Sahip: x
- [x] **0.2** `project.godot` ortak ayarları: Input Map action'ları, physics layer isimleri, autoload stub'ları (`Events`, `GameState`). **S** · Sahip: x
- [ ] **0.3** Level metrikleri: oyuncu boyu, yürüme/koşma hızı, zıplama yüksekliği, max eğim açısı, adım yüksekliği, koridor genişliği, kamera mesafeleri. `docs/level-metrics.md`. **S** · Sahip: x
  > Dünya mekaniklerden önce kurulduğu için bu şart: harita bu ölçülere göre yapılır, sonradan bozulmaz.
- [ ] **0.4** y'nin Godot 4.7.2 kurulumu ve `CLAUDE.md`'ye Godot yolunun eklenmesi. **S** · Sahip: y
- [ ] **0.5** Erken export denemesi: macOS export template'leri, `export_presets.cfg`, boş projeden build alıp açma. **S** · R: Build · Sahip: x
  > Build yoksa Build kriteri 0. Export sorunları son güne kalmasın diye en başta deneniyor.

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

## Aşama 2 — Shader ve görsel katman

- [ ] **2.1** Karakter atlası: monospace fonttan parlaklık sıralı karakter texture'ı (` .:-=+*#@`). **S** · Sahip: ?
- [ ] **2.2** ASCII post-process shader: hücre → parlaklık → karakter → renk. Inspector'dan hücre boyutu ve kontrast. **L** · [P] · R: Görsel · Sahip: ?
- [ ] **2.3** Zoom'a bağlı karışım: uzakta normal 3D, yakında ASCII, yumuşak geçiş. **M** · R: Görsel · Sahip: ?
- [ ] **2.4** Bozulma (corruption) efekti: tamir edilmemiş bölgede glitch, tamirden sonra temiz görünüm. **M** · Sahip: ?
- [ ] **2.5** VFX: sembol parçacıkları (vuruş), ölümde sembollere dağılma, pickup parıltısı. **M** · R: Görsel · Sahip: ?
- [ ] **2.6** Düşmana özel karakter setleri (mask pass). **L** · [K] · Sahip: ?
- [ ] **2.7** Performans kontrolü: shader + ışık ile M1'de FPS. **S** · R: Build · Sahip: ?

## Aşama 3 — Temel component'ler ve altyapı
Mekaniklerin ve AI'ın üstüne kurulacağı ortak parçalar.

- [ ] **3.1** `Events` sinyal otobüsü (bkz. `architecture.md`). **S** · [P] · R: Mimari · Sahip: ?
- [ ] **3.2** `GameState` iskeleti: state enum, sahne geçiş fonksiyonu (akışı Aşama 8'de doluyor). **S** · R: Core loop · Sahip: ?
- [ ] **3.3** `HealthComponent`, `Hitbox`, `Hurtbox`. **M** · [P] · R: Fizik, Mimari · Sahip: ?
- [ ] **3.4** Veri Resource'ları: `EnemyData`, `AttackData`, `SkillData`, `StatBlock`. **S** · R: Mimari · Sahip: ?
- [ ] **3.5** `StateMachine` + `State` temel sınıfı (oyuncu ve AI ortak kullanır). **M** · [P] · R: AI, Mimari · Sahip: ?
- [ ] **3.6** `Interactable` temeli: Area3D, prompt metni, `interact()`. **S** · R: Fizik · Sahip: ?
- [ ] **3.7** `NoiseEmitter`: ses olayı yayar (duyma için). **S** · R: AI · Sahip: ?
- [ ] **3.8** Debug araçları: kafa üstü state etiketi, görüş konisi ve duyma yarıçapı çizimi, FPS göstergesi. Tek tuşla aç/kapa. **M** · Sahip: ?
  > Demoda AI'ı anlatmanın en kolay yolu bu. AI puanının görünür olmasını sağlar.

## Aşama 4 — Oyuncu mekanikleri

- [ ] **4.1** Samuray kontrolcüsü: `CharacterBody3D`, ivmelenme/yavaşlama, zıplama, eğim, coyote time. **M** · [P] · R: Kontrol · Sahip: ?
- [ ] **4.2** Kamera rig: `SpringArm3D` collision, mouse orbit, scroll zoom (2.3'e bağlanır). **M** · [P] · R: Kontrol · Sahip: ?
- [ ] **4.3** Oyuncu animasyonu: `AnimationTree`, idle/walk/run blend + aksiyon state'leri. **M** · R: Görsel · Sahip: ?
- [ ] **4.4** Dodge: i-frame, cooldown. **S** · R: Kontrol · Sahip: ?
- [ ] **4.5** Dövüş: hafif combo (3 vuruş), ağır saldırı, input buffer, hitbox açık pencereleri (`AttackData`). **L** · [P] · R: Kontrol, Görsel · Sahip: ?
- [ ] **4.6** Repair strike: düşmana ekstra hasar, terminali tamir eder. **S** · Sahip: ?
- [ ] **4.7** Game feel: hitstop, kamera sarsıntısı, knockback. **M** · R: Görsel · Sahip: ?
- [ ] **4.8** Etkileşim: `interact` ile terminal/NPC, `RigidBody3D` kutuları itme. **S** · R: Fizik · Sahip: ?
- [ ] **4.9** Ölüm, checkpoint ve respawn. **S** · R: Core loop · Sahip: ?
- [ ] **4.10** Oyuncu sesleri: adım, kılıç, dodge, hasar. **S** · R: Ses · Sahip: ?

## Aşama 5 — Düşman NPC'ler
AI kriteri 25 puan: en kritik aşama. Tasarım kararlarını insan verir.

- [ ] **5.1** `Perception`: görüş konisi + line-of-sight raycast + duyma (`NoiseEmitter`). **M** · [P] · R: AI · Sahip: ?
- [ ] **5.2** Navigasyon sarmalayıcısı: `NavigationAgent3D`, takılma tespiti ve yeniden yol bulma, avoidance. **M** · [P] · R: AI · Sahip: ?
- [ ] **5.3** Alarm yayılımı: düşman oyuncuyu görünce yakındakileri uyarır. **S** · [P] · R: AI · Sahip: ?
- [ ] **5.4** Bug: Patrol → Investigate → Chase → Attack → Return. **L** · R: AI · Sahip: ?
- [ ] **5.5** Worm: sürü ve çevreleme (Wander → Alerted → Surround → Attack → Retreat). **L** · [P] · R: AI · Sahip: ?
- [ ] **5.6** Trojan: Disguised → Reveal → Chase → Attack. **M** · [K] · R: AI · Sahip: ?
- [ ] **5.7** Düşman animasyonu: hıza bağlı blend, hit reaction, ölüm. **M** · R: AI, Görsel · Sahip: ?
- [ ] **5.8** World-space can barı. **S** · R: UI · Sahip: ?
- [ ] **5.9** Düşman 3D sesleri (yaklaşma, saldırı, ölüm). **S** · R: Ses · Sahip: ?
- [ ] **5.10** Yerleşim ve zorluk eğrisi: bölgelere göre düşman sayısı ve tipi. **S** · R: Level · Sahip: ?

## Aşama 6 — Bizim NPC'ler

- [ ] **6.1** Diyalog sistemi: veri tabanlı (Resource), görev durumuna göre değişen metin, diyalog paneli. **M** · [P] · Sahip: ?
- [ ] **6.2** Helper process (müttefik): Follow → Guide → Hide (tehlikede kaçar) → Assist. Rubrikteki "tehlikeye tepki veren müttefik". **L** · [P] · R: AI · Sahip: ?
- [ ] **6.3** Guide NPC: tutorial akışı, kontrollerin oyunda anlatılması, hedef göstergesi. **M** · R: Kontrol, Level · Sahip: ?
- [ ] **6.4** Bölge sakinleri: tamir öncesi/sonrası görünüm ve diyalog. **S** · Sahip: ?
- [ ] **6.5** Etkileşim prompt'u ("E: Konuş"), world-space. **S** · R: UI · Sahip: ?

## Aşama 7 — İlerleme ve görevler

- [ ] **7.1** Görev/bölge durumu: repair terminalleri, bölge tamir bayrakları, Core kapısı. **M** · R: Core loop, Fizik · Sahip: ?
- [ ] **7.2** XP, level, stat puanı (`StatBlock`: Integrity, Power, Clock). **M** · [P] · Sahip: ?
- [ ] **7.3** Skill'ler: Cache Dash, Ping, Defrag Slash (bölge tamiriyle açılır). **L** · Sahip: ?
- [ ] **7.4** Combo açılımları (level'e bağlı). **S** · [K] · Sahip: ?
- [ ] **7.5** Progression ekranı (Tab): stat dağıtma, skill listesi. **M** · R: UI · Sahip: ?
- [ ] **7.6** Pickup'lar: data (XP), heal. **S** · R: Fizik · Sahip: ?

## Aşama 8 — Oyun döngüsü ve UI

- [ ] **8.1** `GameState` akışı: Ana menü → Intro → Oyun ↔ Pause → Game over/Restart → Victory. **M** · [P] · R: Core loop · Sahip: ?
- [ ] **8.2** HUD: can, XP, skill cooldown'ları. Sadece sinyalle güncellenir. **M** · R: UI · Sahip: ?
- [ ] **8.3** Menüler: ana menü, pause, ayarlar (ses), game over, victory. Klavye/gamepad ile gezinme. **M** · R: UI, Ses · Sahip: ?
- [ ] **8.4** Kontroller ekranı. **S** · R: Kontrol · Sahip: ?

## Aşama 9 — Hikaye, intro ve boss

- [ ] **9.1** Senaryo ve diyalog metinleri. **M** · Sahip: ?
- [ ] **9.2** Intro sahnesi: sistem çöküşü → kontrolün oyuncuya geçmesi. **M** · Sahip: ?
- [ ] **9.3** Virus boss: fazlar + oyuncu alışkanlığına adaptasyon. **L** · [P] · R: AI · Sahip: ?
- [ ] **9.4** Boss arenası ve final sekansı → Victory. **M** · R: Level, Core loop · Sahip: ?

## Aşama 10 — Ses

- [ ] **10.1** Audio bus düzeni (Master, Music, SFX), ses ayarının bus'lara bağlanması. **S** · R: Ses · Sahip: ?
- [ ] **10.2** Müzik: menü, keşif, dövüş, boss. **S** · R: Ses · Sahip: ?
- [ ] **10.3** Bölge ambiyansları (3D konumsal). **S** · R: Ses · Sahip: ?

## Aşama 11 — Cila, test ve teslim

- [ ] **11.1** Playtest ve denge: zorluk artışı, hasar/can değerleri. **M** · Sahip: x+y
- [ ] **11.2** Bug düzeltme turu. **M** · Sahip: x+y
- [ ] **11.3** Profiler ile performans kontrolü, ekran görüntüsü. **S** · R: Build · Sahip: ?
- [ ] **11.4** macOS export, konsolda hata kontrolü. **S** · R: Build · Sahip: ?
- [ ] **11.5** README: kontroller, 3D track, özellik → rubrik eşlemesi, credit'ler. **S** · Sahip: ?
- [ ] **11.6** 2-3 dk oynanış videosu: her rubrik kriteri görünsün. **M** · Sahip: x+y
- [ ] **11.7** `pres/` son gözden geçirme ve demo provası. Herkes diğerinin sistemini de anlatabilsin. **M** · Sahip: x+y

---

## Kesme sırası (zaman yetmezse)
1. 2.6 düşmana özel karakter setleri
2. 5.6 Trojan
3. 7.4 combo açılımları
4. 7.3'te üçüncü skill
5. 9.2 intro'yu tek ekran metne indir

**Kesilmez:** 5.4 Bug + 6.2 Helper (2 NPC tipi = AI kriteri), 8.1 menü/game over/restart,
11.4 build, 11.5 README, 11.6 video.
