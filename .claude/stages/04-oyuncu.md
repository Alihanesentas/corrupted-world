## Aşama 4 — Oyuncu mekanikleri

- [x] **4.1** Oyuncu kontrolcüsü (hafif figür): `CharacterBody3D`, ivmelenme/yavaşlama, zıplama, eğim, coyote time. **M** · [P] · R: Kontrol · Sahip: x
  > Kararlar (x, 11 Ara): state'ler Idle/Move/Jump/Fall (`player/states/`, `PlayerState` temeli), çevik his (0,1 s ivme, 0,08 s durma, havada %60; 4.3'te x'in kararıyla 0,18 s ivme, 0,14 s durma, dönüş 14 → 10; en yüksek hız 6 → 4,5 m/s, harita çok hızlı geçiliyordu), hareket yönüne bakar (saldırıda mouse'a dönme 4.5), değişken zıplama (`jump_cut` 0,45). `player/player.tscn` (layer 2, Hurtbox mask 6, HealthComponent i-frame 0,5 s). Test: `tools/tests/test_player_controller.gd` (13/13). Haritada dene: `player/player_test.tscn` (4.2'ye kadar y'nin `walk_camera.gd`'si). Sunum: `pres/04-oyuncu-kontrolcusu`.
- [x] **4.2** Kamera rig: yüksek, izometriğe yakın takip kamerası (≈50°, dar FOV), yumuşak takip, scroll zoom (2.3'e bağlanır), oyuncunun önündeki duvarları saydamlaştırma. Mouse ile nişan noktası (zemine ray). Ölçüler `level-metrics.md`. **M** · [P] · R: Kontrol · Sahip: x
  > Kararlar (x, 11 Ara): zoom uzaklık 9-18 m (FOV 30° sabit), yaw sabit, fareye kayma (%25, en fazla 2 m), duvarda oyuncu etrafında delik. `camera/camera_rig.tscn`: `aim_point` (4.5 bunu okur), `zoom_changed(distance)` (2.3 bunu dinler). Delik: `rendering/cutout/world_cutout.gdshader` + `project.godot` `[shader_globals]`; y'nin `prop_body` ve `trim_dim` materyalleri aynı renklerle bu shader'a çevrildi (zemin değişmedi). Test: `tools/tests/test_camera_rig.gd` (10/10). Sunum: `pres/05-kamera`.
- [x] **4.3** Oyuncu animasyonu: `AnimationTree`, idle/walk/run blend + aksiyon state'leri. **M** · R: Görsel · Sahip: x
  > **Bitti (11 Ara 2026):** `player/player_anim_tree.tres` (BlendTree) + `player/player_animator.gd`. Kararlar (x): geçiş 0,2 sn (ilk 0,1 sn sert bulundu); Locomotion BlendSpace1D (Idle 0, Walk 1,5, Jog 4,5 m/s, gerçek hızla); Jump → `Jump_Start`, Fall → `Jump` döngü; durarak inişte `Jump_Land` (0,5 sn'ye gerili, sonra otomatik Locomotion), koşarak inişte atlanır; Dodge → `Roll` dodge süresine gerili (`dodge_duration`'dan okunur); hasarda `Hit_Chest` tüm vücut OneShot. Yumuşatma (x, oyunda deneyince): blend hıza 0,15 sn'de yetişir (`blend_smoothing`), kontrolcü yumuşatıldı (4.1 notu), dönüşlerde prosedürel eğilme `player/body_lean.gd` (en fazla 8°, sadece yerde, hızla orantılı). State'ler animasyona dokunmaz. 4.5 saldırıları `Body`'ye yeni giriş ya da yeni OneShot olarak eklenir. Test: `tools/tests/test_player_animation.gd` (23/23).
- [x] **4.4** Dodge: i-frame, cooldown. **S** · R: Kontrol · Sahip: x
  > **Bitti (11 Ara 2026):** `player/states/dodge.gd`. Kararlar (x): WASD yönü, yoksa ileri; yerde, ayrıca havada zıplama başına 1 kez (11 Ara, yerçekimi dash sırasında da işler, i-frame aynı); 4 m / 0,35 sn; i-frame ilk 0,25 sn (`HealthComponent.make_invulnerable`); cooldown 0,6 sn; tuş tamponu 0,1 sn. Test: `tools/tests/test_player_dodge.gd`.
- [x] **4.5** Dövüş: veri kablosu ve yazılım araçlarıyla combo'lar (hafif 3 vuruş, ağır saldırı), mouse yönüne saldırı, kablonun prosedürel çizimi ve fiziği (kendi kodumuz), input buffer, hitbox açık pencereleri (`AttackData`). Araç seti tasarım kararı (insana sorulur). **L** · [P] · R: Kontrol, Görsel · Sahip: x
  > Kararlar (x, 11 Ara): 4 silah (kablo, kill blade, fetch kancası, format çekici), sol/sağ tık 2 slot, combo'lar silah başına (zincir 4-5 vuruş + diğer silahtan bağlantı vuruşları), saldırırken yavaş yürüme, fareye dönme, dodge iptal eder. Kablo + blade baştan, kanca + çekiç dünyada bulunur (yer: y ile). Detay: `docs/design.md` Weapons and combos. Sıra: PR1 çekirdek (WeaponData, combo, Attack state, hitbox, manken, animasyon, kablo + blade verisi) → PR2 kablo fiziği → PR3 envanter (4.11) → PR4 kanca + çekiç (4.12). Attack state kararları (x, 11 Ara): tuş tamponu hitbox açılınca (`active_start`) başlar; saldırıyı sadece dodge iptal eder, zıplama etmez; saldırı şimdilik sadece yerde (hava saldırısı PR3); zincir bitince yeni combo için 0,3 sn bekleme.
  > **Açık geri bildirim (x, 11 Ara, ilk deneme):** vuruşlar mankene isabet ediyor ama çok uzaktan da ediyor, yakın durmak bir şey ifade etmiyor. Muhtemel sebep: kablo menzili 4,5-6 m ve genişliği 3-5,5 m, kablo henüz görünmüyor. Sonra dönülecek: menzil/genişlik ayarı (`combat/weapons/*.tres`), hitbox'ı görünür yapan bir debug görünümü, PR2'de kablo görseli.
  > **PR2 (kablo + blade görseli, 11 Ara):** Verlet kablo (`combat/cable/`), saldırı hareketleri (`AttackData.cable_move`), kablo vuruşu uçtaki kapsülden; blade sağ elde. Kararlar (x): isabet kablo ucundan, boşta 0,75 m sarkar, sadece zemine çarpar, blade sağ / kablo sol el. **Açık geri bildirim (x, ilk deneme):** "güzel olmamış, değiştirilecek çok şey var"; detaylar sonraki adımda x'ten alınacak.
  > **Bitti (14 Ara 2026, PR3 cila):** x'in geri bildirimiyle: kablo menzili 3-4 m (kırbaç 3, süpürme 3,5, saplama 4); F3 (`debug_hitboxes`) aktif hitbox'ları kırmızı çizer (`combat/hitbox_debug_view.gd`, her `Hitbox` kendine ekler). Kablo görünüşü: uca incelen tüp (6 → 3 cm), `data_cable.gdshader` (renk geçişi, akan veri darbeleri, uç hızıyla parlama), uçta konnektör. Hareket: uç hedefe yumuşak gider (`CableRope.tip_stiffness`; hazırlık 0,3, vuruş 0,55), kablo %20 bol (`strike_slack`) → kırbaç gibi geride kalıp aşar. Boşta uç kalçadaki `CableHolster`'a takılı (1,1 m halka), vuruştan 0,3 sn sonra geri takılır. Efektler: `combat/vfx/` `HitEffects` (kurbanın Hurtbox'ını dinler) → `HitBurst` (parlama, kıvılcım, vuranın tersine data kanı, 4 sn kalan yer lekeleri, öldüren vuruşta 2,5×); `BladeTrail` vuruş izi. Blade 0,62 m, 12 cm genişlik. Ölçüm: tutuş ekseni `Sword_Attack` ile uyumlu; `Punch_Jab`/`Punch_Cross` kullanan blade_lunge ve blade_pommel'de bıçak geriye bakıyor → x ile Godot'da bakılacak. Testler: `test_cable_rope` (yumuşak uç), `test_cable_attack` (holster, iz), `test_hit_effects` (yeni). Sunum: `pres/09-dovus`.
  > **Animasyonlar (14 Ara 2026, x'in kararları):** UAL2 Standard (Quaternius, CC0) `AnimationLibraryLoader` ile `ual2/` kütüphanesi. Blade zinciri `Sword_Regular_A → B → Sword_Dash_RM → C` (bitiriş 3 vuruş, `AttackData.hits`), kablo aynı kliplerin aynası (`AnimationMirror`, `mirror/`; kendi aracımız, model uzayında yansıtma). Bağlantılar: öbür silahın n. vuruşundan sonra (n+1). vuruş. Root motion gerçek harekete (`player/root_motion.gd`, duvar durdurur). Bitirişte şok dalgası (`combat/vfx/attack_effects.gd`, `shockwave.gd`). Eski yumruk vuruşları kaldırıldı. Testler: `test_animation_mirror`, `test_root_motion` (yeni). Karakter modeli değişimi ASCII shader'dan (2.x) sonra kararlaştırılacak (aday: Quaternius Universal Base Characters + Modular Outfits Fantasy, UAL uyumlu). Silah modeli adayları yerelde `_eval/` (git dışı): 2 CC0 katana (OpenGameArt), Quaternius Medieval Weapons'tan çekiç/mızrak/tırpan; CC0 konnektör bulunamadı.
  > **Tempo ve dodge (14 Ara 2026, x):** 4. vuruş "slow motion gibi" bulundu → `AttackData.clip_end` ile uzun toparlanmalar kesildi (dash klibin 0,8 sn'si 0,6 sn'de, bitiriş 0,9 sn'si 0,75 sn'de); tam combo 3,76 → 2,31 sn. Dodge artık combo'yu bozmaz (sınırsız): `PlayerCombat.note_dodge` combo penceresini dodge + 0,5 sn açık tutar, dodge sırasında basılan tık dodge biter bitmez sıradaki vuruşu başlatır; dodge sonrası ilk vuruş 1,3× hızlı ve 0,15 sn'de 1,5 m ileri atılır (`time_scale`, Attack/kablo/iz/efekt/animatör hep onunla ölçeklenir). Datasheet: `docs/combo-datasheet.md` (`tools/combo_datasheet.gd` üretir).
- [ ] **4.11** Envanter ekranı (`I`): 4 silahı gösterir, sol/sağ tık slotlarına takar (`WeaponInventory` component). **M** · R: UI · Sahip: x
  > Not (x, 15 Ara): silahlara genel bakış güzel ve net olmalı. ASCII'de her silahın kendi stili var
  > (`rendering/ascii/styles/blade.tres`, `wire.tres`, 2.6); envanter önizlemesi aynı stilleri kullanır, yeni silah = yeni stil dosyası.
  > **15 Ara (x, branch `x/ascii-shader`):** kararlar: ASCII terminal paneli + dönen ASCII-shader'lı 3D önizleme ("ikisi birden"),
  > silahlar ASCII çizimle tasarlanır. Yapıldı: `WeaponInventory` (`player/weapon_inventory.gd`: `catalogue`, `owned`,
  > `equip(weapon, slot)` iki slot arasında takas eder, `PlayerCombat.left/right_weapon`'a yazar; sinyaller `slots_changed`,
  > `weapon_added`). `InventoryScreen` (`ui/menus/inventory_screen.tscn`, `inventory` action = **I**, açıkken oyun durur,
  > Esc kapatır; satır üstünde sol/sağ tık = `attack_light/heavy`). Önizleme `WeaponPreview`: kendi dünyası + kendi
  > `AsciiPost`'u, model 50° yatık döner. `WeaponData` yeni alanlar (Look): `ascii_icon`, `ascii_art`, `ascii_style`,
  > `preview_model`. Hook/hammer: sadece görünüm verisi (`combat/weapons/fetch_hook.tres`, `format_hammer.tres`), kilitli `???`.
  > Font ligatürleri kapalı (FontVariation `calt/liga` 0). Test: `-- --ascii --inventory`. **Açık:** takılan silah eldeki
  > modeli henüz değiştirmiyor (katana + kablo hep elde); x test edince kutu işaretlenir; [P] değil.
- [ ] **4.12** Fetch kancası ve format çekici (combo verisi + kendi mekanikleri); bulunma yerleri y ile. **M** · [K] · Sahip: x
- [ ] **4.15** Dövüş okunurluğu: düşman hazırlıkları, dodge ve perfect dodge hissi, karşı vuruş, vurulma yönü. **M** · R: Görsel, Kontrol · Sahip: x
  > Karar (x, 18 Ara 2026), önerilen seçeneklerin hepsi (A1-A5 a). Skill efektleri ve denge PR'ı (#96, #97) main'e girince başlar:
  > 1. **Hazırlık süresi (A1):** Worm 0,45 sn, Bug ve Trojan 0,5 sn.
  > 2. **Dodge ve saldırı sırası (A2):** dodge bekleme 0,4 sn; `CombatDirector`'da iki düşman saldırısı arası en az 0,5 sn.
  >    18 Ara 2026: dodge beklemesi 0,4 ve boss dövüşündeki ortak sıra (0,5 sn) 9.6 ile yapıldı; genel düşman sırası A dalında.
  > 3. **Perfect dodge (A3):** ses, ekranda ASCII "PERFECT" yazısı, kısa renk kayması (chroma).
  > 4. **Karşı vuruş (A4):** perfect dodge sonrası 2 vuruşluk combo dalı, son vuruş geniş yay. **[K]**
  > 5. **Vurulunca (A5):** kamera sarsıntısı + ekranda vuruşun geldiği yönü gösteren işaret.
- [ ] **4.13** Son vuruş kapanışı: combo'nun son vuruşu bir düşmanı öldürür ve yakında başka düşman kalmamışsa yakın çekim + ağır çekim (kill cam). Yarıçap, süre ve yavaşlatma oranı yapılırken x'e sorulur. **S** · R: Görsel · Sahip: x
  > **16 Ara gece (Claude, x yokken; branch `x/kill-cam`, #45'in üstünde):** x uyuduğu için değerler soruldu sayılmadı:
  > **varsayılanlarla yazıldı, x oyunda deneyip seçecek** (hepsi `Player/KillCam` Inspector'unda): yarıçap **10 m**, süre
  > **0,9 gerçek sn**, hız **%25**, kamera **7 m**'ye yaklaşır (ASCII glifleri de büyür), sadece combo bitirişi
  > (`finishers_only`), 2 sn bekleme. Yakın çekim oyuncu ile kurbanın ortasına bakar. Kamera takibi artık gerçek zamanla
  > (hitstop ve ağır çekimde kamera donmaz). Deneme: `player_test.tscn`'de mankeni combo bitirişiyle öldür (mankenler
  > "enemy" grubunda değil, birbirini engellemez). Test: `test_kill_cam.gd` (14 kontrol).
- [x] **4.14** Takedown (infaz): düşmanın canı %25 altına inince kısa süre sendeler, ekranda `[E] TAKEDOWN` çıkar; zamanında
  basılırsa mevcut kliplerden kurulu vahşi bitiriş oynar, düşman parçalanır. **M** · R: Görsel · Sahip: x
  > **15 Ara (x denedi, onayladı). x'in kararları:** klipler mevcut UAL1/UAL2'den birleştirilir (indirme yok); tetik "can düşük + sendeleme";
  > düşman tarafı ayrı bileşen (`TakedownTarget`), Bug/Worm'a eklemek için y'ye sorulacak; görsel: glif parçalanma, kırmızı
  > glif kan, sinematik kamera, ekran efekti, "çok kanlı". **Akış:** `TakedownTarget` (düşmanın altında, göğüs hizası)
  > `HealthComponent.damaged`'ı dinler; can `threshold` (0,25) altına inince `window` (1 gerçek sn) açar: AI düğümleri
  > (`freeze_nodes`) durur, düşmanın Hitbox'ları kapanır, model titrer, oyun %35 hıza iner, `Events.takedown_window_opened`.
  > `PlayerTakedown` (oyuncunun altında) açık pencereleri sinyalle tutar, `reach` (3 m) içindeki en yakını için
  > `Events.takedown_prompt` yayar; `interact` basılınca `target.begin()` ve `Takedown` state'i. State oyuncuyu düşmanın
  > `stand_distance` önüne sabitler, hasar almaz, hareketleri (`TakedownBeat`) sırayla oynatır: her darbe `target.impact`
  > (kan patlaması 10 sn leke, sarsıntı, hitstop), son darbe `target.finish` → `GlyphShatter` (18 fizikli parça + kan gölü),
  > model gizlenir, `health.kill()`, ağır çekim. Kamera `punch_in`'e açı eklendi (yan ve alçak açı, rastgele taraf).
  > HUD: ortada `[E] TAKEDOWN` + boşalan çubuk (tween), takedown adı, son darbede kırmızı ekran (ekranı okumayan shader).
  > Takedown'lar (`combat/takedown/*.tres`): SHRED (4 kesik + ağır bitiriş), IMPALE (kanca, saplama, sökme), EXECUTE
  > (jab, cross, kanca, tepeden kılıç), CLEAVE (çömelip atılma, saplama, yarma). Aynısı üst üste gelmez. Kaçırılan pencere
  > o can boyunca geri gelmez. **x oyunda deneyecek:** kliplerin görüntüsü, süreler, 1 sn pencere, %25 eşik. Test:
  > `test_takedown.gd` (48 kontrol). Deneme: `player_test.tscn` mankenleri.
- [ ] **4.6** Repair strike: düşmana ekstra hasar, terminali tamir eder. **S** · Sahip: x
  > **Karar (x, 17-19 Ara 2026):** F ile ayrı, yavaş tek vuruş (0,6 sn hazırlık, 8 sn bekleme, baştan açık); normal
  > vuruşun 2 katı hasar ve itme; bölge renginde glif halkası ve kısa hitstop. Terminal tamiri 18 Ara'da öğretici shell'e
  > geçince "terminali tamir eder" düştü; 19 Ara x: "hepsini ekleyebilirsin" = dövüş vuruşu **ve** terminale vurunca
  > shell açılır (E ile aynı). Kill -9 (skill 5) bitirici olarak ayrı kalır: level 5, 25 sn, canı az düşmanı bitirir.
  > **19 Ara (Claude, `x/repair-strike`): Yapıldı**, x'in oyunda denemesi bekleniyor. `player/repair_strike.gd`
  > (`RepairStrike`, `Player/RepairStrike`): sadece Idle/Move'dan başlar, hazırlıkta oyuncu %20 hızla yürür; dodge,
  > saldırı, takedown ya da ölüm hazırlığı bekleme harcamadan iptal eder. Hasar = takılı iki silahın ilk vuruşunun
  > büyüğü × 2 × Power (blade 12 → 24), itme 9, hitstop 0,1, sarsıntı 0,45; hedef Kill -9 gibi öndeki 120° konide 2,6 m
  > içindeki en yakın hurtbox. Boşa vuruş 1 sn bekler. Önde 2,5 m içinde bir terminal (RepairTerminal'in, Network PC'nin
  > ya da sistem olayı konsolunun Interactable'ı) varsa vuruş onu açar, bekleme yok; kapı, pickup, NPC açılmaz. y'nin
  > terminal dosyalarına dokunulmadı (aynı Interactable kullanılıyor). Halka rengi en yakın `RegionLight`'ın sakin rengi
  > (`RegionLight.GROUP`), hub'da gri. Test `test_repair_strike.gd` (21). **Açık:** HUD'da F'nin bekleme süresi yok
  > (skill şeridi 1-5 içindir); **x oyunda deneyecek:** 0,6 sn hazırlık ve 8 sn uygun mu, 2 kat hasar fazla mı.
- [x] **4.7** Game feel: hitstop, kamera sarsıntısı, knockback. **M** · R: Görsel · Sahip: x
  > **15-16 Ara gece (Claude, x yokken; branch `x/game-feel`, PR #43'ün üstünde):** Yapıldı, **değerler varsayılan, x oyunda
  > deneyip ayarlayacak** (hepsi Inspector'da). Akış: `Hurtbox` hasar geçince `Events.hit_landed(hitbox, hurtbox, killed)`
  > yayar → `GameTime` (yeni autoload) hitstop verir, `CameraRig` sarsılır. Değerler vuruş verisinde: `AttackData` Feel
  > grubu `hit_stop` (0,05 sn) / `shake` (0,2); ağır vuruş (dash) 0,08 / 0,35, bitirişler 0,06 / 0,3 (3 darbe). Öldüren
  > vuruş ×1,8 hitstop, ×1,6 sarsıntı; oyuncu vurulunca ×1,5 / ×1,8. Hitstop sırasında oyun %5 hızda (0 değil: zamanlayıcılar
  > donmasın), en uzun 0,15 sn. Sarsıntı "trauma" modeli: sarsıntı = trauma², gerçek zamanla söner (hitstop'ta donmaz),
  > lens kaydırma (`h/v_offset`) + en çok 1,5° roll; nişan hesabı bozulmaz. Oyuncu knockback'i: düşmanlarla aynı fikir,
  > state'lerin hızından ayrı vektör (`Player.apply_knockback`), 18 m/s² sürtünme, %80 güç (~0,5 m itilme).
  > Test: `tools/tests/test_game_feel.gd` (20 kontrol). Yan düzeltme: oyuncu sahnesini `preload` eden testler `Events`
  > yüzünden derlenemiyordu → `load()`'a çevrildi (bkz. architecture.md, GameTime). **x'e sorulacak:** hitstop çok mu/az mı,
  > sarsıntı ASCII'de rahatsız ediyor mu (glifler kayıyor), düşman da vurulunca geri itilsin mi (şu an var, 5.x'te y'nin).
- [x] **4.8** Etkileşim: `interact` ile terminal/NPC, `RigidBody3D` kutuları itme. **S** · R: Fizik · Sahip: x
  > **16 Ara gece (Claude, branch `x/push-boxes`, #48'in üstünde):** **Kutu itme yapıldı**, `interact` kısmı y'nin 3.6
  > `Interactable`'ını bekliyor. `PropPusher` (oyuncunun altında, StateMachine'den sonra): oyuncu bir `RigidBody3D`'ye
  > doğru yürürken (girdi yönü ile çarpışma normali ≥ 0,3) kutunun o yöndeki hızını hedefe tamamlayan merkez impulsu verir
  > (devrilmez, kayar). Hedef hız = 2,5 m/s × 40 kg / kütle (en çok 2,5): 20 kg'lık blok 2,5 m/s, 200 kg'lık 0,5 m/s.
  > Deneme: `player_test.tscn` (başlangıcın arkasında y'nin bloğu). Test: `test_prop_pusher.gd` (7 kontrol).
  > **19 Ara (x'in kararları, hepsi a; branch `x/hit-physics`):** 4.7 ve 4.8 kapandı. Ek olarak: vuruşlar fizik objelerini
  > iter (`HitImpulse`, ayrı bileşen; bitiriş `Shockwave`'i ve data patlaması da), dünyaya 10 hafif hurda kutusu
  > (`scrap_crates.tscn`, `world.tscn`'e x'in izniyle tek satır), menülerde "shake" kaydırıcısı (0-100 %, kaydedilir).
  > Interact kısmı y'nin 3.6 `Interactable`'ıyla çalışıyor (terminaller, Guide "Talk", Helper "Free").
  > Test: `test_hit_physics.gd` (12 kontrol). Hitstop/sarsıntı değerleri oyunda denenince ayarlanacak (Inspector).
- [ ] **4.9** Ölüm, checkpoint ve respawn. **S** · R: Core loop · Sahip: x
  > Karar (x, 11 Ara 2026): oyuncu ölünce game over yok, son checkpoint'ten ya da son kayıt (save) noktasından devam eder. `GameState` `Events.player_died`'ı burada dinler.
  > **16 Ara gece (Claude, x yokken; branch `x/death-respawn`, #44'ün üstünde):** Yapıldı. `PlayerLife` component'i
  > (oyuncunun altında): can/ölüm olaylarını `Events`'e verir, ölünce `Dead` state'i (girdi yok, `Death01` klibi, ağaçta yeni
  > `Death` girişi). `GameState` ölümden 2,5 sn sonra `respawn_requested` yayar; oyuncu son checkpoint'e (yoksa başladığı
  > yere) tam canla, 1,5 sn i-frame ile döner, kamera atlar (süpürmez). Haritadan düşmek (y < -40) ölüm. `Checkpoint`
  > sahnesi: zemin halkası + dönen halka + ışın, ASCII `glow` seti, renk sahneden (yanınca yeşil). Deneme: `player_test.tscn`
  > (başlangıcın iki yanında checkpoint, **F4 = öl**). Test: `test_death_respawn.gd` (25 kontrol).
  > **Varsayılanlar, x'e sorulacak:** bekleme 2,5 sn; checkpoint dokununca can doldursun mu (`heal_on_touch`, şu an kapalı);
  > düşmanlar oyuncu ölünce sıfırlansın mı (şu an olduğu gibi kalıyor); ceza var mı (XP kaybı yok). **"Kayıt noktası" (save)**
  > ayrı iş: kaydetme sistemi yok, 7.x/8.x ile konuşulmalı; checkpoint şimdilik sadece sahne içi.
  > **Karar (x, 18 Ara 2026), hepsi a:** checkpoint'e her girişte can dolar (`heal_on_touch` varsayılan açık, aktif
  > checkpoint'e dönünce de); oyuncu ölünce sadece boss sıfırlanır (zaten `BossArena.reset_fight`), diğer düşmanlar
  > olduğu gibi kalır; game over yok. Test: `test_game_loop_polish.gd`.
  > **Karar değişti (x onayladı, y yaptı, 25 Ara 2026):** 3 can hakkı var, 3. ölümde GAME OVER (8.3). Checkpoint sadece
  > can barını doldurur, hak geri vermez. Test: `test_lives.gd`.
- [x] **4.10** Oyuncu sesleri: adım, kablo, dodge, hasar. **S** · R: Ses · Sahip: x
  > 17 Ara 2026 (x, branch `x/adaptive-music`): kendi synth'imizle üretilmiş sesler (`tools/make_sfx.gd`), `Sfx` autoload
  > (`audio/sfx_director.gd`) + `PlayerSounds`: hafif/ağır vuruş savurması, kablo kırbacı, dodge, adımlar, vuruş/öldürme
  > çarpması, oyuncu hasarı (glitch), takedown kesikleri, patlama. Oyuncu sahnesine dokunulmadı (`node_added`).
