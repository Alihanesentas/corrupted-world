## Aşama 1 — Temel asset'ler ve dünya
Önce görünüm ve ölçek, sonra bloklama, sonra giydirme.
Görsel kaynak kararı: **hibrit**. Karakterler (rig + animasyon) hazır CC0 paketlerden,
çevre ve prop'lar primitive/prosedürel. Bölge sahneleri ayrı: `world/regions/<bölge>.tscn`.

Sıra: 1.1 → (1.2, 1.3) → 1.4 · 1.5 → 1.6 → (1.11, 1.12) → **1.13** → (1.9, 1.10) · (1.4 + 1.13) → 1.7 → 1.8
(10 Ara 2026: 1.13 harita genişletmesi giydirme, collision ve NavMesh'ten önce gelir, yoksa o iş tekrar yapılır.)

- [x] **1.1** Art direction: bölge renk paletleri (Memory/Network/Storage/Core), ASCII karakter setleri, monospace font seçimi (lisanslı). `docs/art-direction.md`. **S** · Sahip: x
- [x] **1.2** Karakter asset araştırması: oyuncu (hafif figür; rigged, idle/walk/run/attack/dodge/hit/death), Bug, Worm, Helper NPC, guide, Virus boss. Yoksa primitive/prosedürel alternatif. Lisanslar `assets/CREDITS.md`'ye. **M** · Sahip: x
  > **Oyuncu (bitti, 9 Ara 2026):** Quaternius UAL Standard mankeni (CC0, 13,7k üçgen, yüzsüz, 43 animasyon: idle/walk/jog/sprint, Roll, Punch_Jab/Cross, Sword_Attack, Spell_Simple_*, Pistol_Aim_*, Hit_Chest/Head, Death01, Jump_*, Fixing_Kneeling, Interact). Wrapper `player/player_model.tscn` 1,80 m, `value_lift` ile açık gri. Kablo gibi siluet parçaları primitive olarak eklenecek. (Önceki KayKit Knight ve Grab3D samuray denemeleri kaldırıldı.)
  > **Düşman/NPC modelleri (10 Ara 2026, hepsi CC0, x seçti):** wrapper'lar `value_lift` (+ yeni `tint`) ile, ölçü `docs/level-metrics.md`'ye göre.
  > - Bug = Sci-Fi Essentials `Enemy_Trilobite` → `enemies/bug/bug_model.tscn` (1,0 m). Anim: Idle, Walk, Run, Look (Investigate), Attack, AttackAuto, Hit, TurnOff (ölüm), Hanging.
  > - Worm = Easy Enemy `Snake` → `enemies/worm/worm_model.tscn` (0,6 m, sürü). Anim: `SnakeArmature|Snake_*` Idle, Walk, Attack, Jump. Death yok → ölüm efekti shader/dağılma.
  > - Helper = Animated Robot `Robot` → `npcs/helper/helper_model.tscn` (1,2 m, orta değer, soğuk ton). Anim: `RobotArmature|Robot_*` Idle, Walking, Running, Wave, Yes, No, ThumbsUp, Sitting (saklanma), Death vb.
  > - Virus boss = Sci-Fi Essentials `Enemy_QuadShell` ×3 (4,6 m, koyu kabuk) + `Body` kemiğine bağlı parlayan çekirdek → `enemies/virus_boss/virus_boss_model.tscn`. Anim: Idle, Walk, Run, Charge, Attack, Hit, Look, TurnOff. Faz efektleri 9. aşamada.
  > - Trojan ([K]) = sahnedeki bir prop'un kendisi. Sci-Fi Essentials'ta `Enemy_EyeDrone` da var (indirildi, repoya alınmadı).
  > - Guide = UAL mankeni, soluk yeşil ton + güçlü rim → `npcs/guide/guide_model.tscn` (1,80 m). Anim: oyuncuyla aynı (Idle_Talking, Spell_Simple_Idle, Interact).
  > - Not: Godot import'ta `_Loop` ekini siler (`Idle_Loop` → `Idle`), döngü listelerinde import edilmiş isim kullanılır.
- [x] **1.3** Çevre asset araştırması: modüler tech/sci-fi kit, prop'lar (terminal, kapı, kutu, pickup, kablo, sunucu rafı). **M** · Sahip: y
  > Sonuç: dış paket yok, hepsi primitive + kendi malzemeler. Süs parçaları `world/props/` (memory_slab, pillar, shelf_rack, cable, cable_bridge, landmark_tower, floor_strip), etkileşimliler `world/interactables/` (terminal, door, switch, pushable_block, pickup, pickup_heal). Hepsi `world/props/props_gallery.tscn`'de yan yana. Hareket edecek parçalar ayrı adlı (Screen, Panel, Lock, Lever, StatusLight, Signal, Beacon), etkileşim kodu yok. Yardımcı betikler: `cable_mesh.gd` (eğri kablo), `repeat_mesh.gd` (tekrarlı detay; kayıtlı MultiMesh editör yeniden yüklemesinde hata veriyor). Not: `.tscn` dönüşleri satır satır yazılır.
- [x] **1.4** Import hattı: glTF import ayarları, ölçek kontrolü, collision üretimi, materyal düzeni, klasör yerleşimi. **S** · Sahip: x
- [x] **1.5** Harita layout taslağı: hub + Memory + Network + Storage + Core, yol akışı, landmark'lar, düşman ve NPC yerleri, 5-10 dk oynanış. Diyagram. **M** · [P] · R: Level · Sahip: x
- [x] **1.6** Greybox: CSG/GridMap ile bloklama, metriklere göre. Eğimler, platformlar, engeller. **L** · R: Level · Sahip: y
  > Sonuç: CSG. `world/world.tscn` (sahibi y) → `Navigation` altında `world/regions/` hub, corridors, memory, network, storage, core. Her bölge: `Geometry` (CSGCombiner, çarpışma açık, layer 1; Floor/Walls/Ramps/Platforms) + `Markers` (Marker3D: Terminal, BugSpawnN, WormSwarmSpawn1, TrojanSpawn, Switch, VaultDoor, LandmarkTower, PickupXPN/PickupHealN, PlayerStart, GuideSpot, HelperSpot, CoreGate, BossSpawn, PlayerEntry). Süs yerine aynı ölçüde gri kutular. Duvar ve platform kenarlarında `trim_dim` şerit, zemin `regions/greybox/greybox_floor.tres`. Memory: 5 sütun × 2 sıra blok, ortada geçiş. Network: artı biçimli üst kat (3 m), 6 m köprüler, 2,5 m kestirme. Storage: 7 × 7 raf labirenti (5,03 m koridor), kasa kuzeybatı, şalter güneybatı. Core: 30 m arena, 4 çapraz sütun. Storage ve Core'u 1.7'de x giydirir. Deneme yürüme haritası (r 0,4 m, 35°, 0,25 m basamak): her şey tek parça; kopuklar sadece sütun ve kutu tepeleri ile Memory kutu çıkıntısı (bilerek). Kamera ölçümü (50°, 15 m, fov 30, 1152 × 648): oyuncu hizasında 14,3 m genişlik, 11,1 m derinlik, önde 6,8 m. `world.tscn` içindeki `GreyboxPreview` geçici (1.8 ışık / 4.2 kamera gelince silinir).
- [ ] **1.7** Bölge giydirme: modüler asset yerleşimi, her bölgeye ayırt edici kimlik. **L** · R: Level · Sahip: y (Memory, Network) + x (Storage, Core)
  > **Memory + karantina odası bitti** (14 Ara 2026, y, branch `y/dress-memory`). **Network + ölü bağlantı odası bitti** (15 Ara 2026, y, aşağıda). **Görev açık: Storage ve Core x'te.**
  > Kimlik "sıra sıra ölü bellek hücreleri": gri bloklar yerine `memory_slab` modelleri, zeminde bit ızgarası (`world/props/bit_grid.gd`,
  > 1 m plakalar, sönük "0" / hafif yanan "1" / paslı bozuk, MultiMesh, çarpışmasız), koridorlarda terminale akan `floor_strip`'ler,
  > kuzeybatıda landmark `memory_landmark.tscn` (10 m yarı çıkmış, eğik RAM çubuğu), güney kapıda 2 pillar, kopuk kablo, düşmüş çipler,
  > gizli duvar ipucu (doğu duvar tepe şeridi kesiğin üstünde yok + duvara giren kablo). Karantina: paslı uyarı çerçevesi, engellerde
  > çip blokları ve paslı şerit, çıkışta teal (Network ipucu). Slab çarpışması eski gri blok ölçüsünde (0,9 × 3 × 8) ve düz; eğiklik ve
  > 8,4 m model sadece görsel. Marker'lar değişmedi. Yeni malzemeler `world/props/materials/` (memory_floor, bit_off/on/corrupt,
  > trim_olive/rust/teal, glow_olive); `trim_dim` ve `greybox_floor` değişmedi. Tepe şeritleri tüm üst yüz yerine 8 cm orta çizgi
  > (geniş şeritler filtrede oyuncu kadar parlıyordu); şeritler koyu albedo + ışıma, ışıktan bağımsız.
  > Parlaklık sırası (filtresiz, oyuncu/Bug/Worm modelleri bitlerin üstünde ölçüldü): oyuncu 1,0 > düşman ~0,97 > şerit 0,7-0,8 >
  > yanan bit 0,51 > sönük bit 0,3 > zemin 0,24.
  > **Risk:** yanan bit ASCII glif basamağının hemen üstünde (0,49'un altında filtrede tamamen kayboluyor). **1.8 ışığından sonra
  > `bit_on.tres` ışıması (şu an 0,23) filtre altında kontrol edilmeli.**
  > **Network + ölü bağlantı odası bitti** (15 Ara 2026, y, branch `y/dress-network`, sunum `pres/13-network-giydirme/`).
  > Kimlik "sinyal hâlâ akıyor": `net_floor` (#0B0F11) zemin, bütün şeritler `trim_teal`, router yüzlerinde `=` port çubukları,
  > 5 sütun yerine tek yeni parça `world/props/signal_mast.tscn` (`lit`, `ring_count`, `mast_height`, `base_radius` @export),
  > landmark `landmark_tower.tscn` kuzeydoğu köşede (17.5, 0, −17.5; marker'daki yeri köprü girişlerini kapatıyordu, y kararı),
  > köprü altlarında 4 cm veri hatları (`floor_strip`), bir hat gizli duvara akar. 58 canlı kablo (`net_cable`, 6 cm, hafif teal): yerde 36
  > (demetler, duvar dipleri, yapı araları), asılı 22, asılıların iki ucu da bağlı (köprü altı, yüz, direk tepesi, zemin).
  > Ölü bağlantı: hat koridorda yanık, odada 2,5 m kesik sonra `strip_dead`; router'lar sönük direk (pas yok), sunucu kutuları `net_dead`,
  > 24 kopuk kablo (`net_cable_dead`): bir ucu bağlı, kopuk ucu dikey sarkar ya da yerde durur. Hiçbir kablo çarpışmalı değil; geçit, rampa,
  > kapı ağzı, köprü üstü ve router noktalarının dışında, 2,2 m altında yalnız yüzeye yaslı; direk tepesinden çıkanlar direğin görünmez
  > prizmasının (0,95 m, 4 m) üstünden. Kablo kalınlığı ölçüyle seçildi: 2,2 cm filtre altında hiçbir glif hücresini doldurmuyordu.
  > Yapılar (Network 10, ölü bağlantı 5) CSG'den ayrıldı: çarpışma `Dress/StructureColliders` (eski ölçü, sütunlarda aynı 8 kenarlı prizma,
  > 2-4 cm'lik CSG kenar şeritleri de), görsel `Dress/Structures/Bodies` + `AsciiTag` (`world/props/styles/network_structure.tres`,
  > hazır `network` glifi, parlaklık 0,8, bold 0,4). Zeminde her yapının ayak izinde CSG delik: yoksa yürüme haritası kutu içinde zemin buluyor.
  > Landmark'a `NavBlocker` (`NavigationObstacle3D`, sadece harita oyar): kaide tepesi ada oluyordu. Çarpışma ışınla doğrulandı
  > (~296 bin ışın, fark yok; duvar tepe şeridi 8 cm'e indi), marker'lar aynı, `test_navmesh` yolları yeni collider'lara çevrildi.
  > **Parlaklık kuralı ekranda ölçülür** (filtre altında, gerçek zemin, tam dolu glif hücresi): zemin 0,072 < sönük kablo 0,10-0,12 <
  > yapı 0,131 < canlı kablo 0,19-0,24 < oyuncu 0,31 < Worm 0,42 / Bug 0,44. 4 cm hatlar hücreyi nadiren doldurur; malzeme karosunda
  > zemin 0,041 < `strip_dead` 0,08 < yapı 0,117 < `trim_teal` 0,163. 82 kablo kare süresine en fazla 0,1 ms ekledi.
  > **Açık notlar:** Worm bir router'ın önünde zayıf ayrışıyor (kutusu 0,18 → 0,20; açık zeminde 0,06 → 0,32), x'e not edildi.
  > Landmark lambasının en parlak pikselleri (0,91) Bug'ın (0,91) hemen altında. `bit_on` (0,26) filtre altında `trim_teal`'den (0,19)
  > parlak: Memory malzemesi (y), ayrı işte düzeltilecek.
  > **Storage başladı** (15 Ara 2026, x, branch `x/dress-storage`). Kimlik "tozlu arşiv / parçalanmış disk": labirentin gri CSG
  > duvarları kalktı; yerine `Dress/ShelfColliders` (her duvar hattı tek kutu, greybox ile aynı iz: NavMesh yeniden bake gerekmez) +
  > `Dress/Shelves` (`ShelfRows`, `world/props/shelf_rows.gd`: y'nin `shelf_rack`'ini sıralar boyunca dizer, her parça tek MultiMesh →
  > 65 raf 11 çizim; malzemeler `material_swaps` ile kahverengi). Zemin `SectorGrid` (BitGrid, 2 m sektör, amber dosya izleri, paslı
  > bozuk izler). Malzemeler `storage_*`, `sector_*`, `trim_brown`, `glow_amber`; ASCII: raf/duvar `storage` seti, kutu `chip`.
  > Test: `test_shelf_rows.gd` (15 kontrol). x oyunda baktı (15 Ara): "güzel olmuş".
  > **Arşiv kulesi** (landmark, `world/props/archive_spire.tscn` + `ArchiveSpire`): 11,8 m sabit disk yığını, 7 gümüş plaka (`metal`
  > glif seti, kahverengi bölgeden ayrılsın diye), amber izli; bozukken yalpalayarak döner, okuma kolu plakalar arasında arar;
  > `Events.region_repaired(&"storage")` gelince plakalar 2,5 sn'de düzelir. Gövde: kaide kutusu + yığın silindiri + kol direği.
  > Duvar üst şeritleri 8 cm orta çizgiye indi (Memory'deki gibi; tam genişlik çok parlıyordu). Test: `test_archive_spire.gd` (6).
  > **Karar (x, 17 Ara 2026):** kalan üç parçanın üçü de yapılsın: vault çerçevesi, gizli duvar ipucu, dağınık prop'lar.
  > **17 Ara (Claude, `x/storage-finish`): Yapıldı**, x'in oyunda denemesi bekleniyor. `Dress/VaultFrame`: kasa kapısına
  > disk kapağı gibi çerçeve (gümüş plaka malzemesi, iki dikme + lento, amber şerit, 4 cıvata; 2 m geçiş boş). `Dress/HiddenWallHint`:
  > zeminde güneyden gizli duvarın kesiğine giden, duvara yaklaştıkça büyüyen 6 sönük amber çizgi (`storage_hint.tres`,
  > ışıma `sector_on` ile `glow_amber` arası). `Dress/Clutter`: 3 devrilmiş raf, 7 düşmüş plaka, 5 kutu; raflara 1 m'den,
  > marker'lara 1,3 m'den uzak, kasa odası boş. Hepsi sadece MeshInstance3D, gölge yok, çarpışma yok (NavMesh değişmez).
  > Test `test_storage_dress.gd` (12). **x oyunda deneyecek:** çerçeve ASCII altında kapıyı belli ediyor mu, ipucu fazla mı
  > belirgin, prop'lar labirenti kalabalık gösteriyor mu. Sonra 1.7 kutusu işaretlenir (Core zaten bitti).
  > **Core bitti** (16 Ara 2026, x, branch `x/virus-boss`, 9.4 ile birlikte). Kimlik "sistemin hasta kalbi": duvar ve sütunlar koyu
  > pas (`core_wall`, ASCII `core` seti), zemin `core_floor`, tepe şeritleri `trim_rust`. Landmark yerde: `Dress/CoreHeart`
  > (`world/props/core_heart.gd`): 4 segmentli halka (r 2,6 / 5,4 / 9,6 / 13,2) + duvara uzanan 8 iz, işlemci çekirdeği gibi;
  > MultiMesh, çarpışmasız, dövüşü engellemez. Boss yaşarken halkalar ters yönlerde döner, ışık titrer (pas kırmızısı `core_trace`);
  > boss ölünce 2,5 gerçek sn'de durur ve soluk griye döner ("Core repaired"). Arena kapısı, antivirus terminali ve girişin dışındaki
  > checkpoint 9.4'te. Test: `test_boss_arena.gd`. **Görsel kontrol yapılmadı** (sadece headless test): filtre altında halka
  > parlaklığı x'in Godot kontrolünde bakılmalı.
- [ ] **1.8** Işık ve ortam: `WorldEnvironment`, bölge ışıkları, oyuncuyu yönlendiren ışıklar, gölge ayarları (performans). **M** · R: Level · Sahip: x
  > **Karar (x, 17 Ara 2026):** 1) Genel hava karanlık: düşük ortam ışığı, tek loş soğuk güneş, parlaklığı emissive
  > malzemeler verir. 2) Her bölgede tek renkli dolgu ışığı: bozukken titreyen sönük kırmızı, tamirden sonra 2 sn'de
  > bölgenin sakin rengine geçer (`art-direction.md` aksanları). 3) O anki hedefin üstünde dikey ışık sütunu, hedef
  > değişince taşınır. 4) Gölge sadece güneşte, düşük kalite, 40 m. Işıklar y'nin `world.tscn`'ine dokunmadan ayrı
  > sahnede (`world/lighting/`), `game.tscn`'e eklenir. Claude varsayımı: Core'un ışığı boss ölünce sakinleşir.
  > **17 Ara (Claude, `x/lighting`): Yapıldı**, x'in oyunda denemesi bekleniyor. `WorldLighting` sahnesi (çevre, güneş,
  > 4 `RegionLight`, `ObjectiveBeam`), `game.tscn/Lighting`. Test `test_lighting.gd` (20). **x oyunda deneyecek:** ASCII
  > altında karanlık fazla mı, bölge ışığı titremesi ve tamir sonrası 2 sn geçiş, ışık sütunu uzaktan okunuyor mu, M1
  > fps. Değerler `docs/pending-decisions.md` B'de. Kutu x denedikten sonra işaretlenir.
- [x] **1.9** Collision ve layer ataması (statik dünya = layer 1). **S** · R: Fizik · Sahip: y
  > Sonuç (11 Ara 2026): 9 bölgede de çarpışma ve katmanlar doğru. Her sahnede tek çarpışan kök `Geometry` (layer 1), kapalı çarpışma yok, Marker3D'ler `Markers` altında, çarpışma eklemiyor. `project.godot` katman adları `architecture.md` ile aynı. Rampa/köprü ağızlarında `EdgeTrim` basamağı hesapla arandı (betik `e23c93d` öncesindeki 4 hatayı da buluyor): basamak yok, sahnelere dokunulmadı. Yürüme testinde takılma yok.
  > Hata Ayıklayıcı: `walk_camera.gd` SHADOWED_VARIABLE_BASE_CLASS uyarısı düzeltildi (`size` → `view_size`). `autoload/events.gd` UNUSED_SIGNAL uyarıları (11 adet, x'in dosyası) x'e bildirildi; sinyaller kullanılınca kaybolur.
- [x] **1.10** NavMesh: `NavigationRegion3D`, agent yarıçap/yükseklik, tüm level bake, kopuk alan kontrolü. **M** · [P] · R: AI, Level · Sahip: y
  > Sonuç (11 Ara 2026): `world/navigation/` (y). `bake_navmesh.gd` haritayı `world.tscn`'den tek komutla hesaplar (~1 s): ana harita kapılar kapalı, her kapı için ayrı parça (`world_navigation.tscn` → `Doors/`, başta kapalı, 7.1 `set_door_open()` çağırır; dead link dönüş geçidi iki kapılı tek parça). Ajan 0,4 / 1,8 m, 0,25 m, 40°; hücre 0,1 / 0,05 (`project.godot` `navigation/3d`), kopuk ada sınırı 25. `world.tscn`'e dokunulmadı, walk_test'te `show_navmesh`. Karantina çıkış rampasının altındaki kapalı boşluk `ExitRampFill` ile dolduruldu. Test `tools/tests/test_navmesh.gd`: 58 PASS (ada 0, bütün bölgeler/üst katlar/gizli odalar, kapalı kapılar keser, her giriş kendi odasını açar, geçit genişlikleri). Yeniden hesaplama: `world/navigation/README.md`. Sunum `pres/06-yurume-haritasi/`.
- [x] **1.12** Kaba ASCII shader denemesi: greybox'ın üstünde ilk versiyon. Renk ve kontrast kararları (1.1, 1.7, 1.8) shader altında doğrulansın. Sonra 2.2'de düzgün hali yazılır. **S** · Sahip: x
  > Sonuç `docs/art-direction.md` → "Shader check": düşmanlara daha fazla emission, mimariye parlayan kenar şeritleri (1.6 ve 1.7'de uygulanmalı).
- [x] **1.11** Dolaşma testi: basit kapsül kontrolcüsü ile tüm haritada yürüme ve ölçek kontrolü. **S** · Sahip: y
  > Sonuç: `world/walk_test/walk_test.tscn` (F6): `world.tscn`'i değiştirmeden içine alır; geçici kapsül oyuncu (1,8 / 0,35 m, 6 m/s, 1,2 m zıplama, g 19,6, 40°), yüksek takip kamerası (eğim/uzaklık/FOV Inspector'dan, tekerle 30°/45°), ekranda yerde görünen metreler. Gerçek oyuncu (4.1) ve itme (4.8) değil. Bulunan hata: rampanın bağlandığı platform yüzündeki kenar şeridi 2 cm basamak yapıyordu, kapsül takılıyordu (düzeltildi, `e23c93d`). Otomatik test: bütün rampalar çıkılıyor, 1,8 m çıkıntıya kutusuz çıkılamıyor, kutu + çıkıntı çalışıyor, 2,5 m kestirme atlanıyor. Zıplama 60 Hz adım yüzünden 1,26 m. Kamera 50°/15 m: FOV 30° → oyuncu hizasında 14,3 m genişlik, önde 6,8 m; FOV 45° → 22,1 m, önde 12,4 m.
- [x] **1.13** Harita genişletme ve keşif tasarımı (açık dünya). **L** · R: Level · Sahip: y (tasarım x + y birlikte)
  > 10 Ara 2026 (x, walk test sonrası): greybox oyuncu için çok küçük. Harita oyuncunun kendi keşfedeceği ve keşfederken
  > eğleneceği şekilde büyür: mevcut hâli genişletilir ya da yeniden tasarlanır (karar x + y). Düşünülecekler: bölgeler arası
  > açık alan, isteğe bağlı yollar ve gizli köşeler, kestirmeler, uzaktan görünen landmark'lar, yan görev (7.7) noktaları.
  > Core kapısı son aşamada açılır (7.1). Yeni ölçüler `docs/level-metrics.md`'ye, akış `docs/design.md`'ye yazılır.
  > M1 8 GB: büyüyen harita için performans 2.7'de kontrol edilir.
  > **İlk parça: Memory → Network gizli yol ve karantina odası** (11 Ara 2026, y, branch `y/map-expansion`):
  > `world/regions/quarantine.tscn` (16 × 16 m oda, 3 m yollar, 26,6° rampa, 3 alçak engel, kapıda 2 router sütunu),
  > Memory doğu duvarında gizli açıklık, Network kuzey duvarında 3 m'de geçiş + RouterNorth'a köprü. Kapsül iki yönde
  > takılmadan yürüyor. Haritanın geri kalanı sürüyor.
  > **İkinci parça: Network'ten ölü bağlantı odası** (11 Ara 2026, y, branch `y/dead-link-room`): `world/regions/dead_link.tscn`,
  > Network'ün güneyinde 18 × 20 m, iki katlı (kuzeyde 3 m üst kat: iki platform + 6 m köprü + 26,6° rampa), 3 sunucu kutusu
  > (2 m dar geçit), 2 router sütunu. Giriş Network güney duvarının batı ucundan (~19 m, iki dönüş), çıkış aynı duvarın
  > doğusundan Network alt katına (döngü). Kapsül iki yönde ve üst kata takılmadan yürüyor.
  > **Yedek oda taslağı** (ilk deneme, sıkışık kaldığı için kaldırıldı, başka yerde kullanılabilir): tek katlı oda, iç alan
  > 12 × 12 m, 3 m duvarlar, zemin 13 × 13. Yerel koordinatlar (oda merkezi, kuzey −z; denenen yer dünya (24, 0, 12),
  > ana doğu koridorunun güneyi): doğu duvarında z −4,5..−1,5 arası 3 m giriş; kuzey duvarında x 0'da 2 × 2,5 kapı, 2 m
  > geçit (yan duvarlar x ±1,75, 3 m), ana koridorun güney duvarında aynı hizada 2 × 2,5 kesik. Gizli koridor Z biçimli,
  > 17 m, 3 m iç, 3 m duvar: A Network batı duvarından (dünya z 17) 4,5 m batıya, B dünya x 35'te 8 m kuzeye, C dünya z 9'da
  > 4,5 m batıya, odanın doğu girişine. Alçak engeller 1,5 m: 1 × 2,5 at (2,5, −0,5), 2,5 × 1 at (−1,75, 2,5).
  > Markerlar: `LinkRouter1` < (−4,5, 4,5), `LinkRouter2` = (4,5, 4,5), `LinkRouter3` > (−4,5, −4,5),
  > `SequenceHint` (3, 1,5, −5,8) kuzey duvarı, yüzü güneye; `BugSpawn1` (−3, −2), `WormSpawn1` (3,5, 3), `RewardClock` (0, 0),
  > `PickupXP` (0, 1,2), `CorridorExitDoor` (0, −6,25).
  > **Üçüncü parça: Storage'dan Geri Dönüşüm Kutusu** (11 Ara 2026, y, branch `y/recycle-bin-room`): `world/regions/recycle_bin.tscn`,
  > Storage'ın güneydoğusunda 20 × 20 m, iki katlı (kuzeyde 3 m üst kat: 6 × 5 ve 8 × 5 m platformlar + 6 m köprü, doğu
  > duvarında 26,6° rampa), 3 raf (labirent duvarı ölçüsü) + 2 sunucu kutusu (2 m dar geçit). Giriş labirentin güneydoğu
  > çıkmazından (6,6) dış duvardaki kesikle, L koridor ~18 m. Çıkış 10 m geçitle güney koridoruna (z 38). Storage'da sadece
  > dış duvara kesik ve 3 işaret eklendi, labirentin içi aynı. Kapsül Storage girişinden Merkez'e iki yönde takılmadan yürüyor.
  > **Sonuç (bitti, 11 Ara 2026):** haritaya üç gizli parça eklendi: karantina odası (PR #20), ölü bağlantı odası (PR #22),
  > Geri Dönüşüm Kutusu (PR #24). 11 Ara 2026'da x ve y haritanın bu hâlinin yeterli olduğuna karar verdi.
