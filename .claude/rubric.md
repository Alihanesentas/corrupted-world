# Rubrik özeti — 3D track (100 puan)

Kaynak: ders rubriği PDF'i (repoda yok, x'in bilgisayarında). Seviyeler: Excellent %100,
Good %75, Basic %40, Missing %0. **Excellent = eksiksiz, demoda güvenilir çalışıyor, kopya
değil tasarlanmış, Inspector'dan ayarlanabilir.** Açıklanamayan özellik = Missing.

| Kriter | Puan | Excellent için gereken | Godot karşılığı / bizim plan | Sahip |
|---|---|---|---|---|
| NPC ve düşman AI | 25 | ≥2 farklı NPC tipi, NavMesh agent. Her biri ≥4 state'li state machine. Algılama = görüş konisi + line-of-sight raycast + duyma veya diğer NPC'leri uyarma. Animasyon agent hızını takip eder. Asla takılmaz. | `NavigationAgent3D`, kendi `StateMachine`, `Perception` component (koni + `RayCast3D`/`intersect_ray` + ses olayı), alarm yayılımı. Tipler: Bug, Worm, Helper (müttefik), Virus boss. | y (boss: x) |
| Oyuncu kontrolü ve kamera | 15 | Input System ile karakter kontrolcüsü, yumuşak hareket, zıplama, eğim. Cinemachine kamera, collision ile duvardan geçmez. | `CharacterBody3D`, Input Map action'ları, ivmelenme, `floor_max_angle`. `SpringArm3D` kamera (collision). | x |
| Core loop ve game state | 10 | Net hedef, kazanma ve kaybetme. Ana menü, pause, game over, restart. Merkezi game-state yöneticisi. | `GameState` autoload (MENU, INTRO, PLAYING, PAUSED, GAME_OVER, VICTORY). | x |
| Level ve çevre tasarımı | 10 | Tek tam level, ayrı bölgeler, modüler asset/ProBuilder/Terrain. Işık oyuncuyu yönlendirir. NavMesh tüm levelde doğru bake edilmiş. | Hub + Memory/Network/Storage + Core. CSG/GridMap + modüler asset. `NavigationRegion3D` bake. | y |
| 3D fizik ve etkileşim | 8 | Rigidbody, collider, trigger, layer, raycast doğru kullanımı. ≥2 etkileşimli obje tipi. | Kapı/şalter (repair terminali), data pickup (XP/heal), itilebilir `RigidBody3D` kutular. | y |
| UI ve HUD | 7 | HUD event ile güncellenir. World-space UI (NPC can barı, etkileşim prompt'u). Okunabilir menüler. | HUD (x), düşman can barı + "E: Etkileşim" prompt'u (y). | x + y |
| Animasyon ve görsel geri bildirim | 8 | Rigged karakterler, blend tree (idle/walk/run) + aksiyon state'leri. VFX ve vuruş geri bildirimi. Post-processing dikkatli. | `AnimationTree` + `BlendSpace1D`. Hitstop, kamera sarsıntısı, sembol parçacıkları. ASCII shader = post-process. | x (oyuncu), y (NPC) |
| Ses | 5 | Müzik + NPC ve çevre için 3D konumsal ses. Menüde ses ayarı. | `AudioStreamPlayer3D`, audio bus'lar, menüde slider. | x (müzik, ayar), herkes kendi sistemine SFX |
| Kod mimarisi | 7 | Küçük tek amaçlı component'ler. God class yok. Veri ScriptableObject'te. Sistemler arası event/interface. Temiz git geçmişi. | Component node'lar, `.tres` Resource'lar, `Events` autoload, anlamlı commit'ler. | herkes |
| Build, stabilite, performans | 5 | Standalone build çökmez, konsolda hata yok. Profiler ile kontrol edilmiş sabit FPS. | macOS export, Godot Profiler/Monitors ekran görüntüsü. | x |

## Teslim
- Git reposu + commit geçmişi
- Standalone build (Windows veya macOS). Build yoksa Build kriteri 0.
- 2-3 dk oynanış videosu: **videoda veya demoda görünmeyen özellik notlanmaz.**
- README: kontroller, seçilen track (3D), özelliklerin rubrik kriterlerine eşlemesi,
  her üçüncü parti asset için credit.
- Son hafta canlı demo ve kod soruları.

## Kurallar
- Üçüncü parti art, ses ve font serbest (credit şart). Hazır oyun şablonu/kit yasak.
- AI üretimi kod ancak anlaşılıyorsa serbest. NPC/AI mantığı öğrencinin kendi işi olmalı.
- Hedef oynanış süresi 5-10 dakika: küçük ama tamamlanmış.
