# Görev panosu

Teslim tarihi kesin değil (tahminen 1-2 hafta). Plan 9 Aralık 2026 başlangıçlı ve en geç
~23 Aralık'ta bitecek şekilde. Tarih netleşince milestone'ları güncelle.

Her görevin sonunda: commit + push, sunum dosyası gerekiyorsa `pres/`, PR, kutuyu işaretle.
`[P]` = bitince sunum dosyası gerekir (bkz. `.claude/CLAUDE.md`).

## Sahiplik özeti
- **x: oyuncu tarafı.** Proje iskeleti, samuray, kamera, ASCII shader, dövüş, skill/stat,
  HUD, menüler ve game state, Virus boss, müzik, build.
- **y: dünya tarafı.** AI altyapısı, Bug/Worm/(Trojan), müttefik ve guide NPC'ler, diyalog,
  harita ve bölgeler, etkileşimli objeler, görevler, world-space UI, intro.
- İkisi de kendi sistemlerinin asset'lerini (model, animasyon, ses) bulur ya da üretir.

---

## Faz 0 — Kurulum (9-10 Aralık)
- [ ] **X0** [x] Godot projesini kur: klasörler, `Events` + `GameState` autoload,
      physics layer isimleri, Input Map, ortak component'ler (`HealthComponent`, `Hitbox`,
      `Hurtbox`), `.gitignore` kontrolü. Boş `world_test.tscn`. → merge et, y'ye haber ver.
- [ ] **Y0** [y] Godot 4.7.2 kur ve sürümü doğrula, `CLAUDE.md`'ye kendi Godot yolunu ekle.
      Low-poly çevre ve düşman asset adaylarını listele (lisansla birlikte) → `assets/CREDITS.md` taslağı.
- [ ] **X0b** [x] Samuray modeli ve animasyon adayı bul (idle/walk/run/attack/dodge/hit/death).

## Faz 1 — Dikey kesit (11-14 Aralık) → **M1: tek alanda samuray bir Bug'la dövüşür, zoom'da ASCII görünür**
- [ ] **X1** [x] Samuray kontrolcüsü: `CharacterBody3D`, ivmelenme, zıplama, eğim, dodge.
- [ ] **X2** [x][P] Kamera: `SpringArm3D` collision, mouse orbit, scroll zoom.
- [ ] **X3** [x][P] ASCII shader: hücre → parlaklık → karakter → renk. Zoom'a bağlı karışım
      (uzakta normal 3D, yakında ASCII).
- [ ] **X4** [x][P] Dövüş temeli: hafif saldırı combo'su (3 vuruş), input buffer, hitbox açma/kapama,
      hitstop, kamera sarsıntısı.
- [ ] **X5** [x] Oyuncu `AnimationTree`: idle/walk/run blend + saldırı/dodge/hit state'leri.
- [ ] **Y1** [y][P] AI altyapısı: `StateMachine` + `State` (enter/exit/update), debug label
      (hangi state'te olduğu kafasının üstünde görünsün, demoda çok işe yarar).
- [ ] **Y2** [y][P] `Perception` component: görüş konisi + line-of-sight raycast + `noise_emitted`
      ile duyma. Değerler `EnemyData`'dan.
- [ ] **Y3** [y][P] Bug: Patrol → Investigate → Chase → Attack → Return (≥4 state),
      `NavigationAgent3D`, takılma önleme (stuck timer + yeniden yol), yakındaki Bug'ları uyarma.
- [ ] **Y4** [y] Greybox test alanı: zemin, eğim, engeller, navmesh bake.

## Faz 2 — İçerik (15-18 Aralık) → **M2: oyun baştan sona oynanır (boss hariç)**
- [ ] **X6** [x][P] Progression: XP, level, stat puanı (`StatBlock`), skill'ler (`SkillData`),
      bölge tamirinde skill açılması. Tab ile progression ekranı.
- [ ] **X7** [x] Skill'ler: Cache Dash, Ping, Defrag Slash (bkz. `docs/design.md`). Ağır saldırı + combo varyasyonu.
- [ ] **X8** [x][P] `GameState` akışı: ana menü, pause, game over, restart, victory ekranı.
- [ ] **X9** [x] HUD: can, XP barı, skill cooldown'ları. Sadece sinyalle güncellenir.
- [ ] **Y5** [y][P] Worm: sürü halinde çevreleme (Wander → Alerted → Surround → Attack → Retreat).
- [ ] **Y6** [y][P] Helper process (müttefik NPC): Follow → Guide → Hide (tehlikede kaçar) → Assist.
      Rubrikteki "tehlikeye tepki veren müttefik" bu.
- [ ] **Y7** [y] Harita: hub + Memory + Network + Storage + Core, bölge başına ayırt edici renk ve ışık,
      ışıkla yönlendirme, tüm levelde navmesh.
- [ ] **Y8** [y] Etkileşimli objeler: repair terminali (şalter, bölgeyi tamir eder), data pickup'lar
      (XP/can), itilebilir kutular (`RigidBody3D`), Core kapısı (3 bölge tamir olunca açılır).
- [ ] **Y9** [y] Diyalog sistemi + guide NPC + bölge sakinleri (görev durumuna göre değişen kısa metin).
- [ ] **Y10** [y] World-space UI: düşman can barı, "E: Etkileşim" prompt'u.

## Faz 3 — Boss ve cila (19-21 Aralık) → **M3: tam oyun**
- [ ] **X10** [x][P] Virus boss: fazlar + oyuncunun alışkanlığına adaptasyon (en çok kullanılan
      aksiyonu sayar ve ona karşı hamle seçer).
- [ ] **X11** [x] Müzik, ses bus'ları, menüde ses ayarı.
- [ ] **X12** [x] Düşmana özel ASCII karakter setleri (mask pass). *Kesilebilir.*
- [ ] **Y11** [y] Intro sahnesi (sistem çöküşü → oyuncuya kontrol geçişi).
- [ ] **Y12** [y] NPC/düşman 3D sesleri, ölümde sembollere dağılma efekti.
- [ ] **Y13** [y][P] Trojan: Disguised → Reveal → Chase → Attack. *Kesilebilir.*

## Faz 4 — Teslim (22-23 Aralık)
- [ ] **X13** [x] macOS export, konsolda hata kontrolü, Profiler ile FPS kontrolü (ekran görüntüsü).
- [ ] **Y14** [y] README: kontroller, 3D track, özellik → rubrik eşlemesi, credit'ler.
- [ ] **XY1** [x+y] 2-3 dk oynanış videosu: rubrikteki her kriter görünsün.
- [ ] **XY2** [x+y] `pres/` gözden geçirme, demo provası, her kişi diğerinin sistemini de anlatabilsin.

## Zaman yetmezse kesme sırası
1. X12 düşmana özel karakter setleri
2. Y13 Trojan
3. X7'de 3. skill
4. Y11 intro'yu tek ekran metne indir

**Kesilmez:** Bug + Helper (2 NPC tipi, AI 25 puan), menü/game over/restart, build, README, video.
