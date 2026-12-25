# Mimari sözleşmeler

x ve y paralel çalışabilsin diye ortak kurallar. Değiştirmeden önce diğer kişiye haber ver.
Kurulum Aşama 0'da yapılır. Kimin neye sahip olduğu sadece `.claude/tasks.md`'de yazar.

## Klasör yapısı (repo kökü = Godot projesi)
```
project.godot
autoload/        events.gd, game_state.gd, region_state.gd, progression.gd, settings.gd
components/      health_component.gd, hitbox.gd, hurtbox.gd, state_machine.gd, state.gd, interactable.gd, interact_prompt.gd,
                 hold_interact.gd
player/          player.tscn, player.gd, states/, repair_strike.gd (4.6, F)  (oyuncu artık samuray değil, 9 Ara 2026)
camera/          camera_rig.tscn, camera_rig.gd
combat/          attack_data.gd, attacks/*.tres
progression/     stat_block.gd, skill_data.gd, player_stats.tres, player_stat_link.gd, stat_reward.gd,
                 player_skills.tscn/.gd, skill_effect.gd, skills/ (*.tres veri + cache_dash.gd, ping.gd, defrag_sweep.gd,
                 firewall.gd, kill_nine.gd), screen/ (Tab ekranı 7.5: progression_screen, stat_row, skill_list, point_draft)
rendering/       ascii/ascii.gdshader, vfx/
ai/              perception.gd, navigation.gd, alert_bus.gd
enemies/         enemy_data.gd, bug/, worm/, trojan/, virus_boss/
npcs/            helper/, guide/, residents/, dialogue/
world/           world.tscn + world.gd, regions/ (one scene per region + corridors, greybox/), interactables/, props/ (decor pieces + materials/)
world/lighting/  game lighting (1.8): world_lighting (.gd/.tscn), region_light.gd, objective_beam.gd, game_environment.tres
world/arena/     Core boss fight (9.4): boss_arena.gd, arena_gate.gd, antivirus_terminal (.gd/.tscn)
world/terminal/  öğretici terminal (12.1): shell.gd, virtual_system.gd, terminal_scenario.gd, terminal_goal.gd, commands/
ui/              hud/, menus/, map/ (harita ekranı, 8.5), world_ui/, theme/
game/            game.tscn (oynanan sahne: dünya + oyuncu + kamera + ASCII + HUD + menüler, 8.1), objective_tracker.gd (6.3)
intro/           intro.tscn
audio/           music_director.gd, music_mix.gd, music_heat.gd, engaged_enemies.gd, music.tscn (Music autoload), sfx_director.gd (Sfx autoload) + player_sounds.gd, enemy_sounds.gd, ambience.gd, music/ ve sfx/ (üretilmiş OGG); bus düzeni: default_bus_layout.tres
assets/          models/, textures/, fonts/, CREDITS.md
pres/            sunum dosyaları (bkz. CLAUDE.md)
docs/            tasarım dokümanları
```

## Autoload'lar
- `Events` (`autoload/events.gd`): global sinyal otobüsü. Sadece ekleme yapılır.
  **Ne zaman otobüs, ne zaman node sinyali:** gönderen ve dinleyen birbirini bilmemesi gereken
  farklı sistemlerdeyse (dövüş → HUD, düşman → ilerleme, her şey → ses) `Events`. Aynı sahnede
  ya da ebeveyn/çocuk ilişkisindeyse (Hurtbox → HealthComponent) node'un kendi sinyali.
  Her sinyalin yayan/dinleyen listesi `events.gd`'de yorum olarak durur.
- `DebugAI` (`ai/debug/debug_ai.tscn`, 3.8): AI debug görünümünün seviyesi (OFF / LABELS / FULL), `debug_ai`
  (F1) ile döner, kendi `level_changed` sinyali. Bkz. "Debug görünümü (3.8)".
- `GameState` (`autoload/game_state.gd`): oyun durumu, `enum Phase` (MENU, INTRO, PLAYING, PAUSED,
  GAME_OVER, VICTORY), bölge/görev bayrakları (7.1), sahne geçişleri. API (3.2):
  `change_state(phase)`, `toggle_pause()`, `change_scene(path, phase) -> bool`; akış (8.1): `start_game()`,
  `finish_intro()` (intro bitince), `restart_game()`, `go_to_menu()`, `quit_game()`, sahneler `MENU_SCENE`,
  `GAME_SCENE`, `INTRO_SCENE` (yoksa atlanır). Ekranlar `state_changed`'i dinler (PauseMenu PAUSED, VictoryScreen VICTORY); sinyaller
  `state_changed(previous, current)`, `scene_change_started(path)`. Pause sadece PLAYING'den.
  Koşu istatistikleri (18 Ara, victory ekranı): `play_seconds` (sadece PLAYING, gerçek saniye), `deaths`
  (`player_died` sayar), `reset_run_stats()` (`start_game`/`restart_game` çağırır), `format_duration(sn)`.
  Canlar (y, 25 Ara): `lives` / `MAX_LIVES` (3), `set_lives(n)`, `continue_from_checkpoint()`. Son can bitince GAME_OVER
  (`GameOverScreen`, ağaç durur). Sadece `GameOverScreen` olan sahnede sayılır; checkpoint can hakkı vermez.
- `Settings` (`autoload/settings.gd`, 8.3, 18 Ara): ses (bus başına) ve tam ekran, `user://settings.cfg`'ye kaydedilir,
  açılışta uygulanır. API `get_volume(bus)`, `set_volume(bus, 0..1)`, `is_fullscreen()`, `set_fullscreen(on)`,
  sinyal `changed`. Sadece değiştirilen değer yazılır (yoksa bus düzeninin varsayılanı geçerli). Testler `path`'i
  geçici dosyaya çevirir. Menüdeki `VolumeSlider` ve `FullscreenToggle` bunun üstünden çalışır.
  Ekran sarsıntısı (19 Ara, x): `get_shake()`/`set_shake(0..1)` (`video/shake`, varsayılan 1), menüde `ShakeSlider`;
  `CameraRig._shake` sarsıntıyı bununla çarpar (0 = hiç).

- `GameTime` (`autoload/game_time.gd`, 4.7): `Engine.time_scale`'i yavaşlatan tek yer. `request(scale, gerçek_sn) -> id`,
  `cancel(id)`, `clear()`, `is_slowed()`. En yavaş istek kazanır; ölçek ilk istekten önceki hıza göredir, biri arada
  hızı değiştirirse o korunur. `Events.hit_landed`'i dinleyip hitstop verir (süre `Hitbox.hit_stop`, öldüren vuruşta ve
  oyuncu vurulunca çarpanlı). Kill cam (4.13) de bunu kullanır. **Testler:** `Events`'e dokunan script'i (Player, Hurtbox,
  CameraRig zinciri) test script'i `preload` etmez; `_run` içinde `load()` + tipsiz değişken (bkz. `test_game_feel.gd`).
- `RegionState` (`autoload/region_state.gd`, 7.1, y): bölge tamir bayrakları (`memory`, `network`, `storage`).
  Sadece `Events.region_repaired`'ı dinler (yayan: `RepairTerminal`). API `is_repaired(id)`, `repaired_regions()`,
  `all_repaired()`, `reset()`; kendi sinyalleri `region_flag_set(id)`, `all_regions_repaired` (üçü dolunca bir kez;
  Events'e eklenmedi). Ölüm/respawn bayrağı silmez; sadece yeni oyun (`GameState.scene_change_started(GAME_SCENE)`).
  **Core kapısı (x) için öneri:** açılışta `RegionState.all_repaired()`'a bak, sonra `all_regions_repaired`'ı dinle.
- `Progression` (`autoload/progression.gd`, 7.2, y): XP, level, harcanmamış puan, oyuncunun canlı `StatBlock`'u
  (`stats`), skill listesi ve kilidi (7.3). Ayrıntı: "İlerleme: XP, level, stat (7.2)", "Skill'ler (7.3)".

### Başlangıç sinyalleri (`Events`)
```gdscript
signal player_damaged(current_hp: int, max_hp: int)
signal player_died
signal enemy_killed(enemy_id: StringName, xp: int, position: Vector3)
signal noise_emitted(position: Vector3, radius: float, source: Node3D)  # hearing
signal xp_changed(current: int, to_next: int, level: int)
signal level_up(new_level: int)
signal skill_unlocked(skill_id: StringName)
signal skill_cooldown_started(skill_id: StringName, seconds: float)  # x 17 Ara: PlayerSkills yayar; HUD SkillBar
signal skill_ready(skill_id: StringName)          # x 17 Ara: PlayerSkills yayar (cooldown bitti); HUD SkillBar
signal region_repaired(region_id: StringName)   # &"memory", &"network", &"storage"
signal dialogue_started(npc_id: StringName)
signal dialogue_finished(npc_id: StringName)
signal boss_defeated
signal hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool)  # 4.7: Hurtbox yayar; GameTime, CameraRig
signal checkpoint_reached(checkpoint_id: StringName, spawn: Transform3D)  # 4.9: Checkpoint yayar; GameState, checkpoint'ler
signal respawn_requested                          # 4.9: GameState yayar (ölümden RESPAWN_DELAY sonra); PlayerLife
signal lives_changed(current: int, max_lives: int) # y 25 Ara: GameState yayar; HUD LivesLabel
signal player_respawned(position: Vector3)        # 4.9: PlayerLife yayar; CameraRig (snap), HUD
signal player_health_changed(current_hp: int, max_hp: int)  # 8.2: PlayerLife yayar (açılış, hasar, iyileşme); HUD
signal explosion_happened(position: Vector3, size: float)  # x 17 Ara: DataExplosion yayar; ImpactFx, müzik
signal objective_changed(objective_id: StringName, text: String, target: Node3D)  # 6.3: ObjectiveTracker yayar; HUD ObjectiveIndicator
signal expert_finished(region_id: StringName)     # 12.19: uzman (ExpertNPC, 12.20) alıştırma bitince yayar; ObjectiveTracker
signal system_event_started(region_id: StringName, title: String)  # 12.16: SystemEvents yayar; ObjectiveTracker, HUD
signal system_event_finished(region_id: StringName)  # 12.16: EventConsole commit'te yayar; ObjectiveTracker, HUD
```
`player_damaged` / `player_died`'ı `PlayerLife` yayar (oyuncunun HealthComponent'inden).

- `Music` (`audio/music.tscn`, `audio/music_director.gd`, x 17 Ara 2026, 10.2): uyarlanır techno. Bkz. "Müzik ve ses bus'ları".
- `Sfx` (`audio/sfx_director.gd`, x 17 Ara 2026, 4.10/5.9/10.3): ses efektleri ve ortam sesi. Bkz. "Ses efektleri".

## Physics layer'ları
| # | İsim | Kim |
|---|---|---|
| 1 | world | zemin, duvarlar, statik objeler |
| 2 | player | oyuncu gövdesi |
| 3 | enemy | düşman gövdeleri |
| 4 | npc | dost NPC gövdeleri |
| 5 | player_hitbox | oyuncunun saldırı alanları |
| 6 | enemy_hitbox | düşman saldırı alanları |
| 7 | hurtbox | hasar alan alanlar |
| 8 | interactable | etkileşim alanları, pickup'lar |
| 9 | physics_prop | itilebilir RigidBody3D'ler |

Line-of-sight raycast maskesi: sadece `world` (1). Gözden hedefe ışın bir şeye çarpmazsa
görür (5.1, 14 Ara 2026; önceden `world | player` yazıyordu).

## Render layer'ları
| # | İsim | Kim |
|---|---|---|
| 1 | (varsayılan) | her şey |
| 20 | ascii_mask | `AsciiTwins` ikizleri; sadece ASCII maske kamerası görür (2.6, 15 Ara 2026) |

## CanvasLayer katmanları
ASCII filtresi (10) altındaki her şeyi glyph'e çevirir; okunması gereken 2D yazılar onun üstüne çizilir.
Yeni bir katman açarken bu tabloya satır eklenir.

| Katman | Kim |
|---|---|
| 5 | HUD (`ui/hud/hud.tscn`, 8.2) |
| 6 | Guide paneli (`GuidePanel`, 6.3) |
| 10 | ASCII filtresi (eski `AsciiOverlay`, sadece `ascii_test.tscn`). Oyundaki `AsciiPost` CanvasLayer değil, tam ekran 3D kare: bütün 2D katmanlar onun üstünde kalır |
| 13 | skill ekran flaşı (`SkillFlash`, x 18 Ara 2026; Firewall, Kill -9) |
| 14 | Virus boss barı (`VirusBar`, 9.3) |
| 15 | düşman can barı (`EnemyHealthBar`, 5.8); saldırı uyarısı "!" (`AttackTell`); Ping etiketi (`ScreenTag`) |
| 16 | etkileşim prompt'u (`InteractPrompt`, 6.5) |
| 17 | diyalog paneli (`DialoguePanel`, 6.1) |
| 18 | tamir terminali paneli (`RepairPanel`, 7.1; her `repair_terminal.tscn` içinde) |
| 19 | Tab ekranı (`ProgressionScreen`, 7.5; `Progression` autoload'unun çocuğu) |
| 20 | envanter (4.11) |
| 22 | harita ekranı (`MapScreen`, 8.5) |
| 30 | pause / zafer ekranları (8.1) |
| 100 | F1 debug (`DebugAI`, 3.8) |

## ASCII stilleri (2.6)
- `AsciiStyle` (Resource, `rendering/ascii/ascii_style.gd`): `glyph_set` (atlas satırı: default, floor, enemy,
  player, hub, memory, network, storage, core, metal, trim, chip, cable, glow, pickup, blade, wire, armor, cloth),
  `brightness` (0-2), `depth_fade` (0-1). Ayrım grubu: `outline` (arkasındaki başka stile karşı parlak kenar), `gap`
  (çevresindeki başka stil hücrelerini boşaltır), `colour` + `colour_mix` (0 = sahne rengi, 1 = stil rengi), `bold`.
  Silah/kıyafet setleri **ortak parlak glif paylaşmaz** (gövde `% 8 & @`, blade `/ \ | I`, wire `~ c s S`,
  armor `= [ ] { } H`, cloth `^ v w V W`); yeni set eklerken bu kurala uyulur.
- **Malzemeye göre** (varsayılan): `rendering/ascii/ascii_materials.tres` (`AsciiMaterialMap`, Material → AsciiStyle).
  Yeni prop malzemesi buraya bir satır eklenir; prop sahnelerine dokunmak gerekmez.
- **Asset'e göre** (öncelikli): `AsciiTag` (Node, `@export style`) bir modelin altına konur, altındaki her mesh o stili alır.
  Paylaşılan stiller `rendering/ascii/styles/*.tres` (player, enemy, blade, wire); silah/envanter aynı dosyayı kullanır.
- `AsciiTwins` (`AsciiPost` altında) sahnedeki her mesh'e layer 20'de ikiz verir (stilsizler 0, örter). Maske
  sadece stil numarası taşır (1-255); stil değerleri `style_table` texture'ında (satır = numara). Sonradan
  eklenen mesh'leri `node_added` ile yakalar. MeshInstance3D, MultiMeshInstance3D, kök CSG desteklenir.
- Yeni set: `tools/make_glyph_atlas.gd` `SETS` sonuna eklenir (en çok 15), araç çalıştırılır, `ascii_post.tscn`
  `atlas_columns`/`atlas_rows` rapora göre, `AsciiStyle.glyph_set` enum'u aynı sırayla güncellenir.

## Group'lar
`player`, `enemy`, `npc`, `interactable`, `enemy_alarm` (5.3, `EnemyAlarm` kendini ekler), `world_navigation`
(7.1, yürüme haritası kendini ekler), `door_barrier` (7.1, `SlidingBarrier` gövdesini ekler; navmesh bake'i onu yok sayar).
`dead_link_exit` (7.1, ölü bağlantı odasının iki çıkış barrier'ı; `RouterSequence` açar).
`objective_tracker` (12.19, `ObjectiveTracker` kendini ekler; Helper hedefi buradan okur), `expert` (12.19/12.20: bölge
uzmanı; `region_id` ve `is_done` taşır, bitmemişse bölgenin ilk hedefi).
`core_gate` (12.3, `CoreGate` kendini ekler; `is_wired`, `wired` sinyali; ObjectiveTracker Core hedefinden önce okur).
`system_event` (12.16, `EventConsole` kendini ekler; `region_id`, `is_done`; açık olay boss dövüşü dışında her hedefin önünde).
`hide_spot` (6.2): level'a konan saklanma noktası `Marker3D`'leri; Helper'ın `HideSpotFinder`'ı bonus verir (zorunlu değil).

## Ortak component'ler (Aşama 3)
- `HealthComponent` (Node): `@export max_hp`, `take_damage(amount, source)`,
  sinyaller `damaged(current, max)`, `died`.
- `Hitbox` (Area3D): `@export damage`, `@export knockback`, `hit_stop` (gerçek sn), `shake` (0-1). Aktif/pasif açılıp
  kapanır. Oyuncunun vuruşlarında bu dördünü `PlayerCombat` `AttackData`'dan yazar (Feel grubu: `hit_stop`, `shake`).
- `Hurtbox` (Area3D): Hitbox girince sahibinin `HealthComponent`'ine iletir,
  sinyal `hit(hitbox)`.
- `StateMachine` (Node, 3.5): düz FSM, child `State` node'ları state'lerdir, tek biri aktif.
  `@export initial_state` (boşsa ilk child), `@export actor` (boşsa parent). Sinyal
  `state_changed(from, to)`, alan `previous_state`. Oyuncu ve bütün AI'lar bunu kullanır.
- `State` (Node, 3.5): `enter(previous, data)`, `exit()`, `update`, `physics_update`,
  `handle_input`. Geçişe state kendisi karar verir: `request(&"NodeAdi", {veri})`.
  Aktif olmayan state'in isteği yok sayılır. Hit gibi kısa state'ler `previous_state()`'e döner.
  State script'leri sahibin klasöründe: `player/states/`, `enemies/bug/states/` …
- `NoiseEmitter` (Node3D, 3.7): kendi konumundan `Events.noise_emitted` yayar. `emit_noise(r)`
  tek seferlik, `start_repeating(r)` / `stop_repeating()` her `repeat_interval`'da. `@export`
  `enabled`, `radius`, `source` (boşsa parent), `debug_draw`. Aktörün çocuğu olarak eklenir.
- `Interactable` (Area3D, 3.6) + `InteractPrompt` (Node3D, 6.5): E ile kullanılan nesneler ve `[E] Use` yazısı.
  Bkz. "Etkileşim (3.6, 6.5)".

## Algılama (5.1)
- `Perception` (Node3D, `ai/perception.gd`): düşmanın göz hizasına çocuk, kendi -Z'sine bakar.
  Sadece bilgi verir, karar düşmanın state'lerinde. Sinyaller `target_spotted(target)`,
  `target_lost(last_seen_position)`, `noise_heard(position, source)`, `suspicion_changed(value)`;
  alanlar `suspicion`, `is_alerted`, `can_see_target`, `last_seen_position`, `last_heard_position`.
  `@export data: EnemyData` doluysa görüş/duyma oradan. Görme saniyede 10 kez (mesafe → yatay açı
  → raycast). Duyma: erişim = ses yarıçapı × hearing_radius / 8, duvar arkasında × 0,5; "enemy"
  grubunun sesleri sayılmaz. `debug_draw` → `PerceptionDebug` (koni, duyma çemberi).

## Navigasyon (5.2)
- `EnemyNavigation` (Node, `ai/navigation.gd`): düşmanın CharacterBody3D kökünün çocuğu. Kendi
  `NavigationAgent3D`'sini kurar; gövdeyi o yürütür (yatay hız + ivme, yerçekimi, dönüş, `move_and_slide`).
  Karar vermez: `go_to(hedef, hız)`, `stop()`, `is_moving()`, `has_arrived()`, `get_speed()` (5.7 animasyon),
  `apply_knockback(impulse)`; `movement_enabled = false` iken gövdeye dokunmaz (Hit state'i için).
  Sinyaller `arrived`, `path_not_found` (ulaşılamaz hedef, ör. kapalı kapı: durur), `stuck` (1 sn'de
  0,3 m'den az ilerleme, 2 yeni yoldan sonra: durur). Havadaki/harita dışı hedef en yakın yürünebilir
  noktaya gider. Avoidance: Godot RVO; itilebilir kutuda `NavigationObstacle3D`.
  `is_map_ready()`: harita gerçekten yürünebilir alan içeriyor mu (sahne açılışında birkaç kare boş
  olabilir); hazır olana kadar yol istenmez, o sırada verilen `go_to` bekletilir (5.4).

## Alarm (5.3)
- `EnemyAlarm` (Node3D, `ai/enemy_alarm.gd`): düşmanın kökünün çocuğu, ayak hizasında. Türden bağımsız
  (Bug, ileride Worm). Sadece haber taşır, karar düşmanın state'lerinde. `Events` kullanmaz: her bileşen
  `enemy_alarm` grubuna girer, `raise(hedef_konum) -> int` grubu dolaşır (her karede değil, sadece çağrılınca).
  Erişim `radius` (12 m); `radius × wall_muffle` (6 m) üstünde world ışını, duvar varsa ulaşmaz.
  `raise_cooldown` / `receive_cooldown` 5 sn. Sinyaller `alarm_raised(hedef_konum, uyarılan_sayısı)`,
  `alarm_received(hedef_konum, kimden)`; `enabled = false` iken ne verir ne alır. Alarm verenin üstünde
  kırmızı "!" (`show_mark`), `debug_draw` halka + çizgi (varsayılan kapalı).
- Bug: Chase'e girince (Attack'tan dönüş hariç) son görülen yere alarm; Patrol/Return/Investigate
  alarmı alınca Investigate, kovalama hızıyla. Uyarılan alarmı iletmez, kendisi görüp Chase'e geçerse verir.

## Bug (5.4)
- `Bug` (CharacterBody3D, `enemies/bug/bug.gd`, sahne `bug.tscn`): "enemy" grubu, layer 3. Çocuklar
  `BugModel`, `Perception`, `EnemyNavigation`, `HealthComponent`, `Hurtbox`, `AttackHitbox` (layer 6),
  `StateMachine`. Değerler `bug_data.tres` (EnemyData) + `@export`'lar (`patrol_points: Array[Node3D]`,
  bekleme, bakınma, saldırı arası...). Kararlar state'lerde (`enemies/bug/states/`); `BugState.listen()`
  sinyale sadece aktif state bağlı kalsın diye. Hit ve Dead her durumdan (`Bug` bağlar).
  Ölünce `Events.enemy_killed(&"bug", xp, konum)`, sonra sahneden kalkar.

## Worm (5.5)
- `Worm` (CharacterBody3D, `enemies/worm/worm.gd`, sahne `worm.tscn`): "enemy" grubu, layer 3; Bug'la aynı
  parçalar (`WormModel` instance, Perception, EnemyNavigation, EnemyAlarm, Health/Hurt/AttackHitbox, StateMachine).
  Değerler `worm_data.tres` + `@export`'lar. State'ler `enemies/worm/states/` (Wander, Alerted, Surround, Attack,
  Retreat, Hit, Dead); `WormState.listen()` BugState'in kopyası (ortak taban sonraki ayrı görev).
- `WormSwarm` (Node3D, `worm_swarm.gd`): konumu sürünün evi; çocuk Worm'lar kendileri katılır, üstünde sürü
  olmayan Worm tek kişilik sürü kurar. Karar vermez, paylaştırır: ortak dolaşma noktası, `alert()` /
  `search()`; sinyaller `swarm_alerted`, `swarm_searching`, `wander_moved`. `SwarmRing` (`swarm_ring.gd`, sürünün
  çocuğu `Ring`): hedef çevresinde eşit açılı yerler (`slot_for`, 0,5 sn'de bir), saldırı jetonu
  (`try_take_attack` / `release_attack`), `blind_time` (kimse görmüyorsa arama). Debug: `SwarmDebug`.
- Alarm: fark eden Worm `EnemyAlarm.raise()` (Bug'lar gelir); Wander'daki Worm alarm ya da ses alınca sürü arar.
- `EnemyAnimator` (`enemies/enemy_animator.gd`, düşmanın çocuğu; 5.7): state'ler animasyona dokunmaz. `_ready`'de
  kendi AnimationTree'sini kurar (Locomotion BlendSpace1D → Speed TimeScale → Action Transition: Move/Attack/Hit/Death).
  Girdi `EnemyNavigation.get_speed()` + `StateMachine.state_changed`; klip adları, yer hızları (`walk_speed`/`run_speed`),
  tam görünme hızları (`walk_full_speed`/`run_full_speed`) `@export`. `attack_signal` doluysa saldırı o sinyalle başlar
  (Worm: `bite_started`). Model sahnesine dokunmaz; ortak `Animation` kaynağı değişmez.
- `ModelReaction` (`enemies/model_reaction.gd`): klibi olmayan düşmanda Hit → ezilme, Dead → devrilme (Worm).

## Virus boss (9.3, x)
- `VirusBoss` (CharacterBody3D, `enemies/virus_boss/virus_boss.gd`, sahne `virus_boss.tscn`, ~4,5 m quadshell): "enemy" grubu,
  layer 3. Tek düz `StateMachine`: Dormant (başlangıç), Chase, Melee, Summon, Glitch, Repulse, Lunge, Shift, Dead
  (`enemies/virus_boss/states/`). Faz state değil, üst katmanda değişken: `VirusPhases` (`phase_changed`, eşikler %66/%33,
  sadece yükselir). Öğrenme `VirusHabits`: son vuruşların silahı (`weapon_of(hitbox)`, PlayerCombat'ın `current`'ı) ve oyuncu
  Dodge'unun yanı (sol/sağ/geri/içeri); çoğunluk öğrenilir (`weapon_learned`, `dodge_learned`, `counts_changed`, `forgotten`).
  `VirusHurtbox` (Hurtbox alt sınıfı) öğrenilen silahın hasarını `resistance` ile çarpar (`resisted`). `VirusTactics` faza göre
  sıradaki hareketi seçer (Summon → Glitch → karşı hareket → Melee; cooldown/şans dizileri faz başına); `VirusSpawner` Bug
  çağırır ve `GlitchZone` bırakır. Hareket sayıları `virus_moves.tres` (`VirusMoves`), temel değerler `virus_data.tres`.
- API: `start_fight()`, `reset_fight()` (eve döner, can/faz/öğrenme sıfır, Dormant), sinyaller `fight_started`, `defeated`,
  `strike_started`. Dead sahneden kalkmaz: `Events.enemy_killed(&"virus", 0, konum)` + `defeated`; finali arena yapar.
- `VirusBar` (CanvasLayer 14, boss'un çocuğu): HP, "PHASE n/3", "virus learned: CABLE + dodge LEFT"; F1 etiketleri açıkken sayaçlar.
- Testler: `tools/tests/test_virus_boss.gd`, `test_virus_habits.gd`.

## Core arenası ve final (9.4, x)
- `core.tscn`: `VirusBoss` BossSpawn'da; `Arena` (`BossArena`, `world/arena/boss_arena.gd`) dövüşü yönetir: `Trigger` (Area3D, r 12,5,
  mask player) oyuncuyu görünce `ArenaGate` kalkar, `AntivirusTerminal` kurulur, `boss.start_fight()`. `Events.player_died` →
  boss `reset_fight()`, kapı iner (sahne yeniden yüklenmez; oyuncu girişin dışındaki `CheckpointEntry`'de doğar). Boss ölünce
  `GameTime.request(0.25, 3)` yavaş çekim, `GlyphShatter` ile parçalanma, `CoreHeart.restore()`, 3 gerçek sn sonra kapı açılır ve
  `Events.boss_defeated` (GameState → VICTORY). Sinyaller `fight_started`, `fight_reset`, `finale_started`, `finale_finished`.
- `ArenaGate` (AnimatableBody3D): `close()` / `open()` iki yönlü, çok kez; `door_barrier` grubunda (navmesh bake onu yok sayar).
- `AntivirusTerminal` (`antivirus_terminal.tscn` = `terminal.tscn` + Interactable "[E] Run antivirus"): dövüş sürerken, imza
  varsa ve boss bir şey öğrenmişse deneme başına bir kez `habits.forget()`. İmza bayrağı tek yerden: `has_signature()` →
  `RegionState.has_signature()` (7.1, y; henüz yok) ya da debug `debug_has_signature`.
- `CoreHeart` (`world/props/core_heart.gd`, Core'un yer işareti, 1.7): zeminde segmentli halkalar + iz çizgileri (MultiMesh);
  boss yaşarken döner ve titrer (pas kırmızısı), `restore()` ile durur ve soluk griye döner.
- Test: `tools/tests/test_boss_arena.gd`.

## Debug görünümü (3.8)
- `DebugAI` autoload: F1 her basışta OFF → LABELS → FULL → OFF; `level_changed(level)`. Kendi `CanvasLayer`'ı
  (`overlay_layer` 100) içinde `Labels` (etiketlerin kabı) ve sağ üstte FPS (timer'la, 0,5 sn). 2D olduğu için ASCII
  pass'ten etkilenmez. `allow_in_release` açıkken export'ta da çalışır.
- `EnemyDebug` (`ai/debug/enemy_debug.gd`, düşman kökünün çocuğu, `head_offset`): LABELS'ta overlay'e bir Label ekler
  (durum, önceki durum, şüphe, varsa sürü modu); metin sinyalle, konum açıkken her kare. FULL'de `PerceptionDebug`
  (bir kez), `EnemyAlarm.debug_forced`, `WormSwarm.debug_forced`. Düşmandan `state_machine`, `perception`, `alarm`,
  `swarm` alanlarını okur, olmayanı atlar: yeni düşman tipine aynı node konur.
- Inspector bayrakları (`Perception.debug_draw`, `EnemyAlarm.debug_draw`, `WormSwarm.debug_draw`) debug build'de
  bağımsız çalışmaya devam eder; F1 bunlara `debug_forced` ile eklenir.

## Düşman can barı (5.8)
- `EnemyHealthBar` (`enemies/enemy_health_bar.gd`, düşman kökünün çocuğu, `health` → `HealthComponent`, `head_offset`):
  sadece `damaged` / `healed` / `died` dinler, canı karede okumaz. Kendi `CanvasLayer`'ı (`layer` 15: ASCII 10 üstü, envanter 20,
  pause/zafer 30, F1 100 altı) bu node'un çocuğu; düşman silinince birlikte gider. Gizliyken `_process` kapalı.
- Kafa noktasının altına asılır (F1 `EnemyDebug` etiketi üstüne): ikisi aynı `head_offset`'i kullanır, çakışmaz.
  DebugAI'ye bağlı değildir. Yeni düşman tipine aynı node konur. Metin `AsciiBar.bar_text()` (static) ile.

## Düşman yerleşimi (5.10, y)
- `World` (`world/world.gd`, `world.tscn` kökü): açılıştan bir kare sonra (`call_deferred`) sahnede `world_navigation`
  grubu yoksa `world_navigation.tscn`'i kendi çocuğu olarak ekler; `current_scene` yoksa (headless testler, `bake_navmesh.gd`)
  hiçbir şey eklemez. Böylece `game.tscn`'de harita olur, kendi haritasını taşıyan sahnelerde (bug_test, worm_test,
  playtest, skills_test) ikinci kopya olmaz. `@export add_walk_map` (açık) kapatır.
- Bölge sahnelerinde kökte `Enemies`: `PatrolPoints` (Marker3D, her Bug'a A/B), Bug'lar ve `WormSwarm` altında Worm'lar.
  İsimler bölge önekli ve dünyada tek (`MemoryBug1`, `NetworkWorm5`, `DeadLinkBug2A`...): F1 etiketleri düşman adıyla
  adlandığı için test sahnelerinin `Bug` / `Worm1`'iyle çakışmasın.
- Sayılar (zorluk eğrisi): Memory 6 Bug · Network 4 Bug (2 üst kat, 2 zemin) + iki 4'lü sürü (`WormSwarm1` güneydoğu,
  `WormSwarm2` kuzeydoğu) · karantina 4 Worm sürüsü (baştan dolaşır, parça alarmı yok) · ölü bağlantı 2 Bug + 3 Worm
  (üst kat) · geri dönüşüm kutusu 2 Bug + 4 Worm (üst kat). Hub, koridorlar, Storage ve Core'a düşman konmaz.
  Can/hasar değişmedi (Bug 50/10, Worm 20/6, takedown eşiği %25/%40).
- Checkpoint'ler (`checkpoint.tscn` instance, kökte `CheckpointEntry`): `memory_entry` (güney girişi), `network_entry`
  (batı girişi, zemin), `dead_link_entry` ve `recycle_bin_entry` (giriş koridorlarında). Karantinada yok.
- Test: `tools/tests/test_enemy_placement.gd` (sayılar, isimler, her düşman ve devriye noktası haritada ve hub'dan
  ulaşılabilir, checkpoint id'leri tek).
- Memory'de çıkış sırası (y, 23 Ara 2026, `y/memory-spawn-order`): `memory.tscn/MemoryBugGate`
  (`world/regions/memory/memory_bug_gate.gd`) `Enemies`'i açılışta uyutur (gizli, işlem kapalı, gürültü/alarm
  kopuk; `recycle_bin/recycle_enemies.gd` yardımcısı). Oda boş başlar; uzmanın parça görevi her parçanın yanına
  kendi Bug'ını koyar (x'in `ShardQuest`'i, değişmedi). `Events.expert_finished(&"memory")` sonrası ilk
  `Events.dialogue_finished(&"memory_expert")` (terminal ipucu konuşması) 6 Bug'ı yerlerinde uyandırır. Yükleme:
  `Events.save_committed` gelince uzman `is_done` ise uyanır; bölge tamirliyse ya da sahnede Memory uzmanı yoksa
  (bölge testleri) hemen uyanır. Ölüm sahneyi yeniden yüklemediği için durum değişmez.
  Test: `tools/tests/test_memory_spawn_order.gd`.

## Etkileşim (3.6, 6.5)
- `Interactable` (`components/interactable.gd`, Area3D): nesnenin **çocuğu**, kendi `CollisionShape3D`'si menzil.
  Layer 8 `interactable`, mask 2 `player` (script `_init`'te koyar), `monitorable = false`. Oyuncuyu `body_entered/exited`
  ile tanır (group `player`); autoload yok. Menzildekiler sınıfın static listesinde; **en yakın** (yatay) olan odak alır,
  sadece o prompt gösterir ve `interact` action'ını `_unhandled_input`'ta alır (kullanınca `set_input_as_handled`).
  - Sinyaller: `interacted(actor: Node3D)`, `focus_changed(focused: bool)` (vurgulama için).
  - `@export`: `enabled` (kapalıyken prompt ve tuş yok; açılınca menzildeyse geri gelir), `one_shot` (ilk kullanımda
    kendini kapatır), `action_text` (fiil: "Use", "Open", "Talk"), `prompt`, `prompt_height`.
  - Fonksiyonlar: `interact(actor) -> bool` (koddan kullanmak; kapalıysa false), `is_focused()`, static `focused()`.
  - **Takedown öncelikli:** `Events.takedown_prompt` (sadece dinlenir) açıkken odak yoktur, E takedown'a gider.
  - Kare başına iş sadece odaklı nesnede ve sadece menzilde 2+ nesne varken (yeniden seçim). Silinen nesne listeden
    düşer. Son Interactable ağaçtan çıkınca static durum (`_near`, `_focused`, `_player`, `_takedown_open`) sıfırlanır.
- `InteractPrompt` (`components/interact_prompt.gd`, Node3D): yazının 3D noktası. Metin `[E] Use`, tuş
  `ControlsList.action_keys(&"interact")`'ten. 2D Label + `unproject_position`, kendi CanvasLayer'ı (`layer` 16). İlk
  gösterimde kurulur, gizliyken `_process` kapalı. `Interactable.prompt` boşsa çocuk InteractPrompt, o da yoksa
  `prompt_height`'ta varsayılanı kurulur. Bir nesneye özel görünüm: altına elle InteractPrompt koy, Inspector'dan ayarla.
- **Kullanım (ör. 4.8 kutusu, 7.1 terminal/kapı):** nesnenin altına `Interactable` (Area3D) + çocuğu `CollisionShape3D`
  (menzil, nesneden biraz geniş) ekle, `action_text`'i yaz; nesnenin script'inde:
  ```gdscript
  @onready var _interactable: Interactable = $Interactable
  func _ready() -> void:
      _interactable.interacted.connect(_on_interacted)
  func _on_interacted(actor: Node3D) -> void:
      pass  # kutuyu tut/bırak, kapıyı aç...
  ```
  Geçici kapatma `_interactable.enabled = false`. Kutu taşınırken odak kutuda kalsın istenirse `enabled` açık bırakılır.
- Deneme: `world/interactables/interactable_test.tscn`. Test: `tools/tests/test_interactable.gd`. Uyarı sayısı:
  ControlsList'i yükleyen sahnelerde 26 (Alihan'ın `controls_list.gd:47` uyarısı), diğer test sahnelerinde 25.

## Bölge etkileşimleri (7.1, y)
Hepsi `world/interactables/` altında, tek işli Node script'leri; prop sahnesinin altına Interactable'ın yanına konur.
Ölüm sahneyi yeniden yüklemediği için açılan duvar/kapı, alınan parça ve sayaç node'larda kalır; hiçbiri respawn dinlemez.
- `HoldInteract` (`components/hold_interact.gd`): Interactable'ın yanına konur; E `hold_time` kadar basılı tutulunca
  `completed`, erken bırakma / odak kaybı / Interactable kapanması `cancelled`. Doluş `progress_changed(ratio)` ile
  sahibine gider, bırakınca `release_time`'da boşalır. `hold_time = 0` anında çalışır. HUD'da gösterge yok, doluşu
  sahibi kendi ışığında gösterir.
- `RepairTerminal` (`repair_terminal.tscn` = `terminal.tscn` + Interactable "[E] Hold to repair" + `Hold` 7 sn):
  doluş bitince `Events.region_repaired(region_id)` bir kez; basılı tutarken ekran ve zemin ışığı (`OmniLight3D`,
  gölgesiz) beyazdan bölge rengine dolar. Parlaklık/menzil `@export`. Memory ve Storage aynı sahneyi kullanır.
- Network kasası (`world/interactables/network_pc_case/`): `network_pc_case.tscn` içindeki `Repair` düğümü
  `network_pc_case.gd` ile `RepairTerminal` sınıfından türer. Hedef oku kasayı gösterir. Güç → Veri → GPU
  sırasında her kablo için E 3 sn tutulur. Erken bırakınca ilerleme 0,3 sn içinde boşalır. Hasar, ölüm veya
  Esc aktif işlemi iptal eder. Takılan kablolar korunur. `cable_panel.tscn` her adımın animasyonunu ve sesini,
  `cable_effects.gd` arıza efektlerini ve kablonun takılmasını yönetir. Son bağlantıda fanlar ve kehribar ışık
  açılır, `Events.region_repaired(&"network")` bir kez gönderilir.
- `SlidingBarrier`: `body` (AnimatableBody3D) `open_offset` kadar Tween ile kayar (duvar yere gömülür, kapı paneli kalkar),
  çarpışma gövdeyle gider. Bitince `call_group("world_navigation", "set_door_open", nav_door, true)`: referans yok,
  haritasız sahnede hata yok. Sinyaller `opening`, `opened`. Açık kalır.
- `WallSwitch` (`wall_switch.tscn` = `switch.tscn` + Interactable "[E] Pull"): kol oyuncudan duvara yatar, durum ve zemin
  ışığı beyazdan maviye döner, barrier açılır.
- `LinkRouter` (`link_router.tscn`, "[E] Hold to link", `Hold` 3 sn): sembol (`<`, `=`, `>`, TextMesh), bant ve zemin
  ışığı; sönük beyaz, yanık amber (`glow_link_amber.tres`). Karar vermez, sadece `pressed(router)` yollar. Yanınca prompt'u
  kapanır, sönünce geri açılır.
- `RouterSequence`: `routers`, `order` (varsayılan `> < =`). Doğru basış yakar; yanlış basışta hepsi söner, sıra baştan
  (ceza yok). Bitince router'lar yanık ve sessiz kalır, `barriers` ve `barrier_group` (`dead_link_exit`) grubundaki
  barrier'lar açılır, `link_restored` çıkar (7.2 ödül, 7.7 görev bunu dinler). Sinyaller `progress_changed`, `failed`.
  Grup, farklı bölge sahnelerindeki kapılar birbirine NodePath ile bağlanamadığı için var.
- `SequenceHint` (`sequence_hint.tscn`): duvarda eğik 3 plaka, semboller `order`'dan dizilir, ilerledikçe ambere döner.
- **ASCII notu:** `Label3D` filtre altında görünmez (AsciiTwins sadece mesh'lere maske ikizi verir); yazı için
  `TextMesh`'li `MeshInstance3D` kullan.
- `ShardLock`: kapının parça sayacı; kilitli "[E] Locked n/3" (E bir şey yapmaz), 3/3 "[E] Open". Sinyaller
  `shards_changed(collected, required)`, `unlocked`. `DataShard` (`data_shard.tscn`, `pickup.tscn` görseli + "[E] Take"):
  7.6 pickup'larına kadar geçici; alınınca kaybolur, `lock.add_shard()`.
- Yerleşim: `memory.tscn/Interactions` (terminal, `HiddenWall` + `HiddenWallBarrier`, `HiddenWallSwitch`),
  `quarantine.tscn/Interactions` (`ShortcutDoor` + `Barrier` + `Lock`, `DataShard1-3`),
  `network.tscn/Interactions` (kule tepesinde `NetworkPC`, `HiddenWall` + `HiddenWallBarrier`, mavi `HiddenWallSwitch`,
  Network duvarı gibi görünen `HiddenExitDoor` + `HiddenExitBarrier`), `dead_link.tscn/Interactions` (`LinkRouter1-3`,
  `RouterSequence`, `SequenceHint`, `CorridorExitDoor` + `Barrier`, panel yukarı).
- Router ve kapı gövdeleri yeni engel olduğu için yürüme haritası yeniden bake edildi (`bake_navmesh.gd`).
- **Not:** `game/game.tscn`'de WorldNavigation yok; oyunda yürüme haritasını `world/world.gd` ekler (bkz. "Düşman yerleşimi (5.10)").
- **Testler:** world.tscn artık Interactable taşıdığı için testler ve `bake_navmesh.gd` onu `preload` etmez, `load()` eder.
  Deneme: `world/regions/memory_test.tscn`, `network_test.tscn`. Test: `tools/tests/test_memory_interactions.gd`,
  `test_network_interactions.gd` (gerçek 3 ve 7 sn basılı tutma dahil).

### Storage ve Geri Dönüşüm Kutusu (7.1, y, 16 Ara 2026, `y/storage-interactions`)
- `HiddenFloorSwitch` (Node3D): itilen kutunun (`cover`) altındaki basınç plakası. Kutu yatayda `reveal_distance`
  (1 m) uzaklaşınca plaka, halka ve zemin ışığı görünür, kalıcı. Plakanın `Trigger`'ı (mask sadece player) oyuncu
  basınca bir kez: plaka çöker, ışık beyazdan ambere, `barrier.open()`. Sinyaller `revealed`, `pressed`. Kutu
  y'nin `pushable_block.tscn`'i, iten x'in `PropPusher`'ı (4.8); ikisine dokunulmadı.
- Vuruş fiziği (4.7/4.8 eki, 19 Ara, x): `HitImpulse` (`world/props/hit_impulse.gd`, Area3D, layer yok, mask 5+6) bir
  `RigidBody3D`'nin çocuğu olur; açılan `Hitbox` onu hitbox'tan uzağa iter (`knockback × 3` N·s, %45 yukarı, biraz dönme),
  `Hitbox.reaches` ile tek taraflı vuruşu sayar, hasar/hitstop/XP yok. `Shockwave` (bitiriş halkası) ve `DataExplosion`
  `physics_prop` (9) katmanındaki gövdeleri kendisi fırlatır. `scrap_crate.tscn` (4 kg, 0,6 m) + `scrap_crates.tscn`
  (10 kutu: Hub, Memory, Network, Storage), `world.tscn` kökünde `ScrapCrates` (Navigation dışında; navmesh sadece
  layer 1'i okur). Test: `test_hit_physics.gd`.
- `TrojanTrigger`: sahte dosya (kilitsiz `DataShard`) + `sense` Area3D (2,5 m, mask player; E menzili 1,2 m'den büyük).
  Oyuncu yaklaşınca dosya ve etkileşim yazısı kaybolur. Sahte dosya görev ilerlemesine sayılmaz.
  `trojan_spawner.gd` yalnızca kendi `triggered(at)` sinyalini bir kez dinler ve Trojan'ı `TrojanSpawn` konumuna ekler.
- Trojan (5.6, `enemies/trojan/`): `memory`, `network`, `quarantine`, `dead_link` ve `recycle_bin` bölgelerinde birer tuzak.
  Disguised → Reveal (0,8 sn) → Chase → Attack. Oyuncuyu kaybedince Return ile yerine döner ve açık bekler.
  Darbede Hit, ölümde Dead. Can 70, hız 4 m/sn, hasar 15, menzil 1,5 m, saldırı aralığı 1,5 sn.
  Takedown eşiği %25. Alarm vermez, Bug seslerini kullanır.
- `SignatureReward`: oda kapısının `Barrier`'ı açılmaya başlayınca (`opening`) bir kez `barrier_group`
  (`recycle_bin_exit`) açılır ve `signature_acquired` çıkar; bayrak `has_signature()`. Integrity +1 (7.2) ve
  boss'taki kullanım (9.3) bu sinyali dinler.
- Yerleşim: `world/regions/storage_interactions.tscn` (y), `world.tscn`'de `Navigation/StorageInteractions`,
  Storage'la aynı transform (-60, 0, 0); `storage.tscn` (x) değişmedi, konumlar onun `Markers`'ından okundu:
  kasada terminal (`region_repaired(&"storage")` → `ArchiveSpire` durulur), `VaultDoor` + `VaultDoorBarrier`
  (yere gömülür, `StorageVaultDoor`), güneybatı çıkmazında `VaultSwitch` (WallSwitch), güney duvar kesiğinde
  `HiddenWall` + `HiddenWallBarrier` (`StorageHiddenWall`), güneydoğu çıkmazının ortasında `PushableBlock` +
  `HiddenFloorSwitch` (gizli duvarı açar).
  `recycle_bin.tscn/Interactions`: `DeletedFile1-3` (biri üst katta, `lock` → kapının `Lock`'u), köşede `FakeFile` +
  `TrojanSense` + `TrojanSpawn` + `TrojanTrigger`, `CorridorExitDoor` (`door.tscn`, 90° dönük, `Interactable` +
  `Barrier` panel yukarı + `Lock` = `ShardLock`: "[E] Locked n/3" → "[E] Open", 3/3'te kendiliğinden açılmaz),
  `SignatureReward`. `corridors.tscn/Interactions`: koridor duvarı gibi görünen `HiddenExitDoor` +
  `HiddenExitBarrier` (`CorridorsHiddenExitDoor`). İki barrier `recycle_bin_exit` grubunda.
- Şalter, terminal ve kapılar için yürüme haritası yeniden bake edildi. Kutu (layer 9) bake'e girmez.
- Test: `test_storage_interactions.gd` (gerçek oyuncu kutuyu `PropPusher` ile iter), `test_recycle_bin_interactions.gd`.
  Bu iki test `Events` kullanan sınıflara tip vermez (`Node`), derleme sırası yüzünden.
- Görev düşmanları (y, 23 Ara 2026, `y/storage-enemies`): `storage_interactions.tscn/QuestEnemies` altında
  `SwarmSpotA` (11.66, 11.66; `WormSwarmSpawn1` ile aynı) ve `SwarmSpotB` (5.83, -5.83), `XpTrap1-5` ve
  `StorageEnemyWaves` (`world/regions/storage/storage_enemy_waves.gd`). Uzman parça görevini başlatınca
  (`Events.shard_collected(&"storage", 0, ...)`) iki noktada 3'er Worm'luk sürü, bulmaca çözülünce
  (`Events.expert_finished(&"storage")`) aynı yerlerde 4'er Worm'luk yeni sürü (eskiler yaşıyorsa kalır) ve 5 tuzak
  kurulur. Worm'lar çalışma anında üretilir, sahnede yok (`test_enemy_placement` sayıları değişmez).
  `xp_trojan_trap.tscn`: `trojan_trap.tscn` gibi, sahte dosya yerine `pickup.tscn` görseli (`FakeXp`, alanı kapalı,
  XP vermez); 2,5 m'de `StorageTrojanN` doğar. `TrojanTrigger.fake_file` artık `Node3D` (DataShard ise [E]'si
  kapanır). Tuzaklar: PickupXP1, PickupXP2, PickupHeal1 marker'ları, (-11.66, 0), (0, 17.49). Yükleme:
  `Events.save_committed` gelince uzman `is_done` ise ikinci dalga ve tuzaklar gelir; bulmaca aşamasında hiçbiri,
  görev aşamasında uzman başa döner ve tekrar konuşunca ilk dalga gelir. Test: `test_storage_enemy_waves.gd`.
- **Tamir terminali paneli** (`world/interactables/repair_panel/`, 18 Ara 2026): `repair_terminal.tscn` içinde `RepairPanel`
  (CanvasLayer 18, %85 ekran). `HoldInteract.started` açar; `cancelled`, `Events.player_died` ve PLAYING dışına çıkış
  (Esc) kapatır, Esc/ölümde `HoldInteract.cancel()` tamiri yarıda bırakır. `completed` → "REPAIR COMPLETE", 1 sn sonra
  kapanır. Oyun durmaz. Parçalar: 16:10 monitör (StyleBoxFlat çerçeve, `crt_glass.gdshader`: tarama çizgisi, vinyet,
  parlama), `TypingScreen` (`TerminalLines` .tres, bölge başına; `$ ` satırları tuş tuş, `key_typed`), `KeyboardView`
  (`KeyboardLayout` ANSI, `_draw` ile etek + başlık, `tap()`), `KeyClick` (kodla üretilen `AudioStreamWAV`, `SFX` bus),
  `MusicMute` (Music bus'ı 0,2 sn'de kısıp susturur, kapanınca geri; bus layout dosyasına dokunmaz).
  Router'larda panel yok. Test: `test_repair_panel.gd`.

## Savaş düzeni (x, 17 Ara 2026)
- `CombatDirector` (Node, `ai/combat_director.gd`): hedefin (oyuncunun) çocuğu, `CombatDirector.of(hedef)` ilk
  kullanımda yaratır. Hedefle savaşan her düşman (Bug + Worm) üye: aynı anda en fazla `max_attackers` saldırı
  sırası (x: 3, oyun testinden sonra 4), iki sıra arasında `attack_gap`; sırası olmayanlar `ring_radius` (3 m) halkasında eşit açılı yerde,
  halka yavaşça döner (`orbit_speed_deg`), arada bir üye içeri adım atıp çıkar (`feint_*`, aynı anda 1).
  API: `join/leave`, `slot_for`, `can_attack`, `try_take_attack`, `release_attack`, `has_turn`, `is_feinting`.
- `CombatMember` (Node, `ai/combat_member.gd`): düşmanın kodla eklenen çocuğu (`_add_combat_parts`, sahneler
  değişmedi). `StateMachine.state_changed`'i izler: `fight_states` (Bug: Chase/Attack/Hit, Worm: Surround/Attack/Hit)
  dışına çıkınca ayrılır; sıra sadece saldırı state'ine taşınır, saldırı bitince geri verilir; `turn_time` içinde
  kullanılmayan sıra geri verilir. State'ler sadece `combat.slot()`, `try_attack()`, `has_turn()` sorar.
  Bug Chase: sırası yoksa halkada bekler (uzaksa koşar, yakınsa `circle_speed` ile döner), sırası varsa koşup ısırır.
  Worm Surround: yer `combat.slot()`; ısırmak için hem director sırası hem sürünün kendi sırası (sürü başına 1) gerekir.
- `AttackTell` (Node3D, `enemies/attack_tell.gd`): hazırlıkta kırmızı parlama (mesh `material_overlay`, bitince
  `hit_flash_overlay` meta'sındaki malzemeyi geri koyar) + başın üstünde 2D "!" (CanvasLayer 15, can barıyla aynı). Attack state'i
  `start(saniye)` / hitbox açılınca ya da çıkışta `stop()`.
- Test: `tools/tests/test_combat_director.gd` (15/15).

## Kamera ve duvar deliği (4.2)
- `CameraRig` (`camera/camera_rig.tscn`): `@export target`. `aim_point` (farenin oyuncu ayak
  yüksekliğindeki zemin noktası), sinyal `zoom_changed(distance)`. Sarsıntı (4.7): `add_trauma(0-1)`, trauma² kadar
  `h/v_offset` + hafif roll, gerçek zamanla söner; `Events.hit_landed`'den kendisi ekler.
- `PlayerLife` (`player/player_life.gd`, 4.9): ölüm ve respawn. Ölünce `Dead` state + `Events.player_died`; `GameState`
  `RESPAWN_DELAY` (2,5 gerçek sn, pause'da durur) sonra `respawn_requested` → son checkpoint (`GameState.respawn_transform`)
  ya da başlangıç noktası, tam can, 1,5 sn i-frame, Idle. `fall_death_height` (-40) altı ölüm. Dead'deyken can başka yerden
  dolarsa ayağa kalkar. `HealthComponent.kill()` i-frame'i aşar. Game over yok (x, 11 Ara).
- `Checkpoint` (Area3D, `world/interactables/checkpoint/checkpoint.tscn`, sahibi x): `@export id`, `Spawn` Marker3D (oyuncu
  +Z'sine bakar), `heal_on_touch`. İlk dokunuşta yanar, `checkpoint_reached` yayar; başka biri yanınca söner. Sahne
  değişince `GameState.clear_respawn_point()`.
- `KillCam` (`player/kill_cam.gd`, oyuncunun altında, 4.13; x 16 Ara 2026 kuralı): oyuncunun öldüren
  vuruşunda kurbanın `radius`'unda (8 m) en az `crowd_min` (3) yaşayan başka "enemy" varsa `chance` (%35) ile ve `cooldown`
  (6 sn) arayla `GameTime.request(slow_scale, duration)`. Kamera zoom'u yok. Takedown kamerası (`player/states/takedown.gd`,
  x 17 Ara): `close_up` açık, hafif yakın (`TakedownData.camera_distance` ~9 m, pitch ~40), dövüş çizgisini yandan gören ve
  arada duvar (`wall_mask`) olmayan tarafa döner, iki taraf da kapalıysa normal açı; odak oyuncunun kayacağı nokta ile
  düşmanın ortası (göğüs hizası). Her takedown'ın son darbesi kısa ağır çekim (`final_slow_*`, ~0,5 sn).
  Sinyal `triggered(victim)`. Kamera artık gerçek zamanla
  takip eder (hitstop/ağır çekimde ağırlaşmaz).
- Takedown (4.14): `TakedownTarget` (Node3D, `combat/takedown/takedown_target.gd`) düşmanın altında göğüs hizasında;
  `health`, `freeze_nodes` (AI düğümleri, kök değil), `visual` (model). Fazlar READY → OPEN (sendeleme penceresi) → LOCKED
  (takedown sürüyor) → SPENT; tam can gelince READY. API: `begin()`, `impact(strength, from)`, `finish(strength, from)`,
  `release()`. Oyuncu tarafı `PlayerTakedown` (`player/player_takedown.gd`, `Player.takedown`) + `Takedown` state'i
  (`player/states/takedown.gd`); veri `TakedownData` / `TakedownBeat` (`combat/takedown/`). Animatör `beat_started`'ı
  dinler (`PlayerAnimator.play_clip`). Efekt `GlyphShatter` (`combat/vfx/glyph_shatter.gd`). `CameraRig.punch_in` artık
  isteğe bağlı `yaw_offset`, `pitch` alır.
  Bağlı düşmanlar (y, 16 Ara): Bug (eşik 0,25) ve Worm (0,4); düşmanda `freeze_nodes` = StateMachine, EnemyNavigation, EnemyAnimator, Perception (yeni düşman, ör. Trojan, aynısını kullanır).
- `PropPusher` (`player/prop_pusher.gd`, 4.8): oyuncu `RigidBody3D` prop'a yürürken ona kütlesine göre hız verir
  (`strength` kg, `max_push_speed`); StateMachine'den sonra durmalı (o karenin çarpışmaları).
- `Player.apply_knockback(impulse)` (4.7): yürüme hızından ayrı tutulan itme, `move()` içinde eklenir, sürtünmeyle söner,
  duvar içine gideni yutar. Oyuncu kendi Hurtbox'ı vurulunca `knockback_scale` (0,8) ile kendine uygular.
- Dünyadaki duvar/prop materyalleri `rendering/cutout/world_cutout.gdshader` kullanır
  (`albedo_color`, `roughness_value`, `emission_color`, `emission_energy`). Yeni duvar
  materyali de bunu kullanmalı, yoksa oyuncunun önünde delik açılmaz. Global shader
  parametreleri (`project.godot`): `cutout_center`, `cutout_radius`.

## Yumuşak hedef kilidi (x, 17 Ara 2026)
- `AttackAssist` (Area3D, `player/attack_assist.gd`, `player.tscn`'de oyuncunun çocuğu, mask 4 = enemy): yakındaki
  düşmanları `body_entered/exited` ile tutar. `PlayerCombat.attack_started`'ta fare yönüne `assist_angle` (40°) ve
  `assist_range` (5 m) içinde en uygun düşmanı seçer (açı + `distance_weight` × mesafe), vuruş boyunca
  `PlayerCombat.aim_direction()` ona bakar (fare yönü artık `aim_direction_free()`). Uzaksa oyuncuyu `apply_knockback`
  ile `stop_distance`'a kadar iter (hız √(2·sürtünme·mesafe)). `enabled` kapatır. Jolt alanları StaticBody görmez:
  eğitim kuklası seçilmez, gerçek düşmanlar CharacterBody3D. Test: `tools/tests/test_attack_assist.gd` (7/7).

## Oyuncu animasyonu (4.3)
- `PlayerAnimator` (`player/player_animator.gd`): state'ler animasyona dokunmaz; bu node
  `state_changed`'i dinleyip `player/player_anim_tree.tres`'deki `Body` (Transition) girişini
  seçer, yatay hızı `Locomotion` blend'ine yazar, `HealthComponent.damaged`'de `Hit` OneShot'ını
  tetikler. Yeni state = `STATE_TO_ANIM`'a bir satır + gerekirse ağaçta yeni giriş.
- Model `player/player_model.tscn` içinde `AnimationTree` (root_node `../Mannequin`). Döngülü
  klipler `ModelVisuals.looping_animations`'ta.

## Müzik ve ses bus'ları (10.1, 10.2; x, 17 Ara 2026)
- Bus'lar (`default_bus_layout.tres`): `Master`, `Music` (-9 dB, 17 Ara'da 6 dB kısıldı, efekt 0 = `AudioEffectLowPassFilter`, normalde kapalı),
  `SFX`. Ses efektleri `SFX` bus'ına, müzik `Music`'e. Menü ve pause'da `volume` (Master) ve `music` (Music)
  kaydırıcıları (`VolumeSlider.bus_name`).
- Müzik dosyaları kendi synth'imizle üretilir: `tools/make_music.gd` (+ `tools/music/synth.gd`), 128 BPM, A minör,
  8 ölçü = 15 sn döngü. Katmanlar `audio/music/music_<ad>.ogg`: `pad`, `perc`, `kick`, `bass`, `lead`, `danger` (aynı
  uzunluk, birlikte çalar), `menu` (ayrı döngü), `sting` (tek sefer "drop"). Yeniden üretmek:
  `"$GODOT" --headless --path . --script tools/make_music.gd -- <wav_klasörü> <ffmpeg>` sonra `--import`.
- `Music` autoload: sekiz katman (`pad`, `perc`, `kick`, `bass`, `lead`, `danger`, `swell` = crescendo yükselişi,
  `puzzle` = sakin çanlar) tek `AudioStreamSynchronized`'da baştan çalar, kaymaz; sadece ses seviyeleri değişir (gerçek
  zamanla, slow-mo etkilemez). Kural `MusicMix` (`audio/music_mix.gd`, Resource): faz + heat + swell + puzzle + düşük can +
  ölüm → katman başına 0-1. Katman eşikleri (heat): perc 0,02-0,15, kick 0,1-0,3, bass 0,3-0,55, lead 0,6-0,85.
  Crescendo: oyun katmanları sakinken x0,7 (`calm_gain`), heat 1'de tam; `Music` bus low-pass'ı sakinken 4500 Hz, heat ile
  20 kHz'e açılır.
- Heat (`MusicHeat`, `audio/music_heat.gd`, Resource): `goal` vuruşla +0,12, öldürmeyle +0,3, takedown en az 0,8, son
  vuruştan 4 sn sonra saniyede 0,12 düşer; duyulan `value` hedefe saniyede 0,3 hızla tırmanır (~3 sn crescendo), 0,6 ile
  iner. Tırmanırken `swell` katmanı çalar (`(goal - value) * 3`). Düşman sayısı tabanı: `EngagedEnemies`
  (`audio/engaged_enemies.gd`, Music'in çocuğu) oyuncuyu fark etmiş (`Perception.target_spotted` … `target_lost`) ya da
  dövüş durumundaki (`Chase`, `Attack`, `Hit`, `Alerted`, `Surround`, `Retreat`) yaşayan düşmanları sayar (her düşman
  `node_added` ile bir kez bağlanır, kare kare tarama yok); `floor_by_count` 1 → 0,25, 3 → 0,55, 6+ → 0,95.
- Bulmaca/konuşma: `Events.dialogue_started` … `dialogue_finished` ya da `Music.set_puzzle(true/false)` (iç içe sayılır)
  açıkken ve oyuncuyla dövüşen düşman yokken `puzzle` katmanı çalar, dövüş katmanları x0,12'ye iner. Dövüş kazanır.
- Can %30 altı: `danger` + pad yarıya + low-pass 2500 Hz. Pause: ses x0,4 + low-pass 700 Hz. Ölü: x0,15.
  MENU/INTRO: sadece `menu`. GAME_OVER: pad 0,4. VICTORY: pad + lead + perc. Takedown öldürmesi: `sting` + heat 1.
  Boss (9.3) için `Music.set_boss(true/false)`: açıkken heat tam. MENU fazı heat/boss/ölüm/konuşma durumunu sıfırlar.
  `Music.duck(db, sn)`: büyük anlarda (Sfx: öldürme, patlama) karışımı kısa süre kısar.
- Headless'ta (testler, check.sh) çalma başlatılmaz (dummy sürücü playback'leri bırakmıyor, çıkışta leak), mantık çalışır.
  Test: `tools/tests/test_music.gd`.

## Skill efektleri (x, 18 Ara 2026, `x/skill-fx`)
- `SkillFx` (`combat/vfx/skill_fx.gd`, `game.tscn`'de `CombatChaos`'un yanında, `camera_rig`): y'nin skill dosyalarına
  dokunmaz, sadece dinler. `PlayerSkills.skill_used` (`node_added` ile bulur, Progression geç ekliyor) → skill'in sesi,
  sarsıntısı, ekran efekti; `Events.hit_landed`'de hitbox bir `SkillEffect`'in altındaysa (`SkillFx.skill_of`) o skill'in
  vuruş efekti. Skill id'sine göre: `cache_dash` hız çizgisi izi (`GlyphTrail`) + parça saçılması; `ping` iki sonar halkası,
  bulduğu her düşmanda "!" (`ScreenTag`); `defrag_sweep` altın zemin dalgası, her vuruşta parça + ek 0,1 sn hitstop;
  `firewall` / `kill_nine` (PR #85) ekran flaşı (`SkillFlash`, katman 13) + 0,25 sn %30 yavaşlama, Kill -9 hedefte büyük
  kırmızı saçılma. Bilinmeyen id: ek efekt yok. Bütün değerler `SkillFx`'in export'larında.
- Yardımcılar (`combat/vfx/`, kendini kurar ve siler): `GlyphBurst` (kan/leke yok, ASCII'de glif saçılması),
  `GlyphTrail`, `SkillFlash`, `ScreenTag` (2D etiket, `AttackTell` gibi ASCII'nin üstünde).
- Sesler `skill_dash`, `skill_ping`, `skill_sweep`, `skill_wall`, `skill_kill` (`sfx_voices.gd`, `make_sfx.gd`).
- Test: `tools/tests/test_skill_fx.gd`.

## Ses efektleri (4.10, 5.9, 10.3; x, 17 Ara 2026)
- Dosyalar kendi synth'imizle: `tools/make_sfx.gd` (+ `tools/music/sfx_voices.gd`), `audio/sfx/<ad>.ogg` ya da varyantlı
  `<ad>_1`, `<ad>_2`… (ffmpeg'in yerleşik Vorbis'i sadece stereo yazar). Yeniden üretmek:
  `"$GODOT" --headless --path . --script tools/make_sfx.gd -- <wav_klasörü> <ffmpeg>` sonra `--import`.
- `Sfx` autoload (`audio/sfx_director.gd`): `play(ad, konum_ya_da_null, db) -> bool` rastgele varyant, ±%8 pitch, `SFX`
  bus; 2D havuz (8) oyuncu sesleri, 3D havuz (24) dünyadaki sesler; aynı sesten en çok `max_voices` (3) aynı anda.
  `played(ad, konum)` sinyali (testler). Events'ten: düşmana `hit_landed` → `hit` (+ öldürürse `kill`), oyuncuya →
  `hurt`; `takedown_impact` → `slash` (+ son darbede `kill`); `explosion_happened` (varsa, PR #64) → `boom`. Öldürme ve
  patlamada `Music.duck(5 dB, 0,35 sn)`.
- Yardımcılar (Sfx'in çocukları, sahnelere dokunmaz, `node_added` ile bağlanır):
  `PlayerSounds` (`audio/player_sounds.gd`): `PlayerCombat.attack_started` → `swing_light` / `swing_heavy` (knockback ≥ 5
  ya da combo sonu) / `lash` (kablo); `Dodge` durumu → `dodge`; adımlar 0,05 sn'lik Timer ile (1,6 m'de bir `step`).
  `EnemySounds` (`audio/enemy_sounds.gd`): her düşmana çalışırken `IdleVoice` (AudioStreamPlayer3D, `bug_chitter` /
  `worm_hiss`, -16 dB, 16 m); `target_spotted` → `<tür>_alert`, `Attack` → `<tür>_bite`, `Hit` → `<tür>_hurt`, ölüm →
  `<tür>_death`. Tür sınıf adından (Bug → bug, Worm → worm), bilinmeyen tür `bug` seslerini kullanır.
  `Ambience` (`audio/ambience.gd`): oyuncu sahneye girince `World/Navigation` altındaki bölgelerin merkezini (Markers
  ortalaması) bir kez okur; 0,5 sn'lik Timer en yakın bölgenin `amb_<bölge>` döngüsüne 2 sn çapraz geçer (-20 dB).
- Test: `tools/tests/test_sfx.gd`.

## Input Map action'ları
`move_forward`, `move_back`, `move_left`, `move_right`, `jump`, `attack_light`,
`attack_heavy`, `dodge`, `repair`, `interact`, `skill_1`, `skill_2`, `skill_3`,
`zoom_in`, `zoom_out`, `pause`, `open_progression` (Tab: `ProgressionScreen`, 7.5), `debug_hitboxes` (F3: aktif hitbox'ları
kırmızı çizer, `HitboxDebugView`; her `Hitbox` kendine ekler).
`toggle_ascii` (F2), `inventory` (I: envanter ekranı, 4.11), `open_map` (M: harita ekranı, 8.5), `debug_kill` (F4: sadece test sahneleri dinler, oyuncuyu öldürür),
`debug_ai` (F1: AI debug görünümü, `DebugAI`, 3.8).
Play-test (`game/playtest.tscn`, `DebugSpawner`): `debug_spawn_bug` (F5), `debug_spawn_swarm` (F6), `debug_spawn_helper` (F7),
`debug_spawn_trapped` (F8: kapana kısılmış Helper + 2 Bug), `debug_guide_point` (F9: Guide hedefi), `debug_clear` (F10).
Sadece `playtest.tscn` dinler; asıl `game.tscn`'e girmez.
7.2 (sadece `progression/progression_test.tscn` dinler): `debug_add_xp` (K: +50 XP), `debug_spend_integrity` (7),
`debug_spend_power` (8), `debug_spend_clock` (9). 1/2/3 skill tuşları olduğu için 7/8/9.

## Vuruş yayı (x, 17 Ara 2026)
- `AttackData.hit_arc` (derece, toplam): vuruş sadece saldıranın baktığı yönün etrafındaki bu açıda iner (180 = ön yarı,
  360 = her yön, spin'ler). `PlayerCombat.start_attack` aktif `Hitbox`'a `arc_degrees` + `arc_origin` (oyuncu) yazar;
  `Hurtbox` `hitbox.reaches(global_position)` false ise hasarı almaz. `arc_origin` boş (düşmanlar, patlama) = sınırsız.
  Kablo: `CableDriver.hit_segments` 7 (yakın öndeki hedefi de vurur).

## Harita ekranı (8.5, x 17 Ara 2026)
- `ui/map/map_screen.tscn` (`MapScreen`, CanvasLayer 22, `game.tscn`'de en sonda, `world` = `../World`). `open_map` (M) açar/kapatır,
  Esc kapatır; açıkken oyun durur (envanter gibi), oyun başka bir ekranla durmuşsa açılmaz. Minimap yok.
- Çizim `MapGrid`'den (`ui/map/map_grid.gd`, saf veri): yürüme haritasının (`world_navmesh.res`) poligonları üstten
  bir metin ızgarasına basılır. Kapı parçaları (gizli duvarlar) çizilmez. **y bölgeyi değiştirip navmesh'i yeniden
  hesaplayınca harita kendiliğinden güncellenir**, elle çizim yok.
- Hücre en yakın alan düğümüne gider (`MapScreen.AREAS`: World/Navigation altındaki `Hub`, `Memory`, `Network`, `Storage`,
  `Core`, yan odalar; ad, glif, renk, bölge bayrağı, menzil). Yeni bir alan eklenince bu listeye satır eklenir.
- Gösterilen: oyuncu oku (`^ > v <`, `forward()`), hedef `X` (`Events.objective_changed`), terminaller `T` (`RepairTerminal`),
  bölge adı + `[OK]`/`[--]` (`RegionState`; tamir edilmemiş bölge koyu). Fog of war, zoom, pan yok (x'in kararı).
- Test: `tools/tests/test_map_screen.gd`. Ekran görüntüsü: `-- --map` ile açık başlar.

## Envanter (4.11)
- `WeaponInventory` (Node, `player/weapon_inventory.gd`, oyuncunun altında): `catalogue` (tüm silahlar, sırayla),
  `owned`, `slot(i)`, `equip(weapon, slot)` (0 = sol tık, 1 = sağ tık; diğer slottaysa takas), `add_weapon(weapon)`
  (pickup'lar, 4.12). Sinyaller: `slots_changed(left, right)`, `weapon_added(weapon)`.
- `InventoryScreen` (`ui/menus/inventory_screen.tscn`, `@export inventory`): `I` açar, oyunu durdurur. Silahın görünümü
  `WeaponData` Look grubundan: `ascii_icon`, `ascii_art`, `ascii_style` (eldeki modelin `AsciiTag`'iyle aynı dosya),
  `preview_model`.

## Vuruş ve öldürme efektleri (x, 16 Ara 2026)
- `CombatChaos` (`combat/vfx/combat_chaos.gd`, `game.tscn`'de tek node, `camera_rig`): `Events.hit_landed` ve
  `takedown_impact` dinler, düşman sahnelerine node eklemeye gerek yok. Düşman vuruşu: kan (`HitBurst`), model beyaz
  parlar ve ezilir (`HitFlash`). Öldürme: model gizlenir, `GlyphShatter` parçaları, `DataExplosion`. Oyuncu vuruşu:
  model kırmızı parlar, az kan. Model/ölçü/renk düşmanın `TakedownTarget`'ından (`visual`, `body_size`, `body_color`).
  Kendi `HitEffects`'i olan gövde (manken) sadece parlar.
- Kan paleti (2.5, x, 17 Ara 2026): `BloodPalette` (`combat/vfx/blood/blood_palette.gd`, Resource: spray başı/ortası/sonu,
  leke, parça rengi, damla çarpanı `amount`). `BloodPalette.for_body(node)` gövdenin `data` (`EnemyData.id`) anahtarıyla
  `combat/vfx/blood/palettes.tres`'ten (`BloodPaletteSet`: `default_palette`, `by_enemy`) seçer; düşman sahnelerine alan
  eklenmez. Yeni düşman için `palettes.tres`'e bir satır. `HitBurst.palette` (eklemeden önce), `GlyphShatter.blood_color`
  `CombatChaos`, `TakedownTarget` ve `HitEffects`'te ayarlanır. Test: `test_blood_palette.gd` (12).
- `HitFlash` (`combat/vfx/hit_flash.gd`, statik): `flash(model, renk, sn)` (mesh'lere ortak `material_overlay`),
  `squash(model, oran, sn)`.
- `DataExplosion` (`combat/vfx/data_explosion.gd`): flaş, ışık, `Shockwave`, kıvılcım; 0,12 sn açık küre `Hitbox`
  (layer 5 player_hitbox, `damage` 12) düşmanlara normal Hurtbox yoluyla vurur, ölen düşman da patlar (zincir).
  physics_prop (9) gövdelerini fırlatır.
- `ImpactFx` (HUD, `ui/hud/impact_fx.gd` + `.gdshader`, Root'un ilk çocuğu, sadece oyun görüntüsünü büker): ekranı okuyan
  shader, `chroma` (RGB ayrışma), `blur` (merkeze zoom blur), `glitch` (kayan satırlar), `flash` (beyaz). Anlar: düşmana vuruş,
  öldürme, oyuncu vurulması (`hit_landed`), patlama (`Events.explosion_happened`, uzaklığa göre zayıflar), takedown darbeleri.
  Hepsi 0 iken gizli (maliyet yok). Kan izleri 10 sn, patlama yerde 8 sn yanık izi bırakır, kan yağdırır.
- `ScreenFlash` (HUD): takedown darbeleri + `player_damaged` (kaybedilen cana göre) + can `low_share` (%30) altındayken
  kalp atışı döngüsü (`player_health_changed`).

## Işık ve ortam (1.8, x, 17 Ara 2026)
- `WorldLighting` (`world/lighting/world_lighting.tscn`, `game.tscn/Lighting`, `world` = `../World`): y'nin
  `world.tscn`'ine dokunmaz; `_ready`'de dünyanın `GreyboxPreview/WorldEnvironment` ve `Sun`'ını çıkarır (iki
  WorldEnvironment çakışır). Test/deneme sahneleri greybox ışığıyla kalır.
- `Environment` (`game_environment.tres`): koyu arka plan, ortam ışığı 0,18, glow. `Sun`: loş soğuk, sahnedeki tek
  gölgeli ışık (ortogonal, 40 m). Diğer bütün ışıklar `shadow_enabled = false`.
- `RegionLight` (`region_light.gd`, OmniLight3D, `Regions/` altında 4 tane): `region_path` (dünyaya göre) üstüne
  `height` m'ye konur. Bozukken pas kırmızısı, kademeli titreme (`base_energy` × (1 − dip)); `Events.region_repaired`
  ile `fade_seconds`'ta `calm_color`'a geçer, titreme durur. Core `Events.boss_defeated` ile sakinleşir. Yüklenirken
  `RegionState.is_repaired` ise anında sakin.
- `ObjectiveBeam` (`objective_beam.gd`): `Events.objective_changed`'in hedefine gider, hedef yoksa gizlenir. Gölgesiz,
  ışıksız (unshaded, additive) 30 m silindir + ayağında küçük ışık; yavaş nabız.
- Test: `tools/tests/test_lighting.gd` (20).

## Guide NPC ve hedef göstergesi (6.3, x, 17 Ara 2026)
- `Guide` (`npcs/guide/guide.tscn`, StaticBody3D, layer npc): `game.tscn`'de, `game.gd` onu hub'ın `GuideSpot`'una
  `PlayerStart`'a bakacak şekilde koyar (`place_at`). Yürümez. State'ler (`npcs/guide/states/`, `GuideState` tabanı):
  `Idle` (başlangıç yönüne döner) → `Greet` (oyuncu `Sense` küresinde, `greet_radius` 6 m: döner, bir kez el sallar)
  → `Teach` (`Talk` Interactable "[E] Talk"; `Events.dialogue_started/finished(&"guide")`) → `Greet`. Oyuncu
  `leave_radius` (15 m) ötesine gidince tutorial durur.
- Tutorial verisi: `Tutorial` (`greeting`, `steps`, `outro`) + `TutorialStep` (`text`, `done_actions`), varsayılan
  `npcs/guide/default_tutorial.tres`. Metinde `{action}` Input Map'ten tuşa çevrilir (`TutorialStep.fill_keys`,
  `ControlsList.action_keys`). `TutorialRunner` adımları oynatır, girdiyi sadece izler (yemez); sinyaller `started`,
  `step_shown`, `step_done`, `outro_shown`, `finished(completed)`. `GuidePanel` (CanvasLayer 6) bunları gösterir;
  6.1 diyalog sistemi gelince panel değişebilir, runner ve veri kalır.
- `ObjectiveTracker` (`game/objective_tracker.gd`, `game.tscn/Objectives`): hedef sırası sabit (`region_order`:
  memory → network → storage), sonra `core` (hedef `BossArena`), dövüşte `virus` (hedef boss), boss ölünce boş.
  Bölge hedefi: bitmemiş uzmanı varsa uzman (id `<bölge>_expert`, "Talk to the MEMORY expert"), yoksa o bölgenin
  `GuideWaypoint`'i, yoksa `RepairTerminal`'in gövdesi. Sadece sinyalle değişir (`Events.region_repaired`,
  `Events.expert_finished`, `BossArena.fight_started/fight_reset`, `Events.boss_defeated`) ve `Events.objective_changed`
  yayar. Helper'ın Guide durumu (12.19) bu hedefe götürür, hedef değişince yenisine döner; tracker yoksa (test haritası)
  en yakın açık `GuideWaypoint`'e. Helper `game.tscn`'de oyuncunun yanında başlar.
- `ObjectiveIndicator` (`ui/hud/objective_indicator.tscn`, HUD'un içinde): sağ üstte `OBJECTIVE / > Repair MEMORY  42 m`;
  hedef ekrandaysa üstünde `v`, değilse (ya da kameranın arkasındaysa) kenarda hedefe dönen `>`. Ok her karede kamerayı
  izler, sadece hedef varken çalışır.
- Testler: `test_objectives.gd`, `test_objective_indicator.gd`, `test_guide.gd`, `test_game_goal.gd`,
  `test_helper_objective.gd`.

## Bölge uzmanları (12.20, x, 18 Ara 2026, kararlar U1a, U2a)
- `ExpertNPC` (`npcs/expert/expert_npc.tscn`, StaticBody3D, layer npc, `expert` grubu): yerinde durur, oyuncu
  `face_radius` (8 m) içindeyse ona döner, iş bitene kadar başında amber "!" (`Mark`, 30 m'den uzakta gizli).
  `Talk` (Interactable, "[E] Talk") + `Talker` (y'nin 6.1 `DialogueTalker`'ı) + kendi `RepairPanel`'i (devre modu).
- Akış: `intro` diyaloğu biter ve oyuncu hâlâ yakınsa `open_exercise()` paneli `puzzles` ile açar. Çözülmeden
  kapanırsa sonraki konuşma `retry`, sonra yine panel. Panel `committed` → `is_done`, `Progression.add_xp(xp_reward)`,
  `Events.expert_finished(region_id)`, panel kapanınca `hint` diyaloğu; sonraki konuşmalar `summary`.
- Veri: bölge başına bir `*_expert.tscn` (kök `expert_npc.tscn`'den türetilmiş) ve 4 `Dialogue` .tres
  (`npcs/expert/<bölge>/`). Memory uzmanı `game.tscn/Experts/MemoryExpert`, Memory kapısının hemen içinde
  (dünya (3.5, 0, -45)); Network uzmanı (45, 0, 3.5, OR), Storage uzmanı (-45, 0, 3.5, XOR). `ObjectiveTracker` uzmanı grupla bulur (dünyanın altında olması gerekmez).
- Test: `test_logic_expert.gd`.

## Diyalog (6.1, y, 17 Ara 2026, `y/dialogue`)
- Veri (`npcs/dialogue/`, Resource): `Dialogue` (`npc_id`, `speaker`, `branches`) → `DialogueBranch` (`condition`,
  `lines`) → `DialogueLine` (`speaker` boşsa diyaloğunki, `text`). `Dialogue.pick_lines()` şartı tutan **ilk** dalı
  seçer (sıra = öncelik, son dal şartsız yedek); konuşma başında bir kez, ortada değişmez.
- `DialogueCondition`: `repaired`, `not_repaired` (bölge id'leri), `all_regions`, `min_level`; `is_met()` sadece
  `RegionState` ve `Progression.level`'ı okur. Panel ve talker oyun durumunu bilmez.
- `DialogueTalker` (Node): NPC'nin altında `Interactable`'ın (`action_text` "Talk") yanına konur; `interactable` boşsa
  kardeş "Interactable". `interacted` → `start(actor)`: satırları seçer, paneli ilk konuşmada kendi çocuğu olarak kurar
  (`panel_scene`), Interactable'ı kapatır (prompt gizlenir), `Events.dialogue_started(npc_id)`, paneli açar. Kapanış:
  son satır, oyuncu yatayda `leave_radius` (6 m) dışı (0,25 sn'lik Timer), `Events.player_died`, NPC silinmesi
  (`_exit_tree`); hepsinde `Events.dialogue_finished` bir kez, Interactable geri açılır. Aynı anda tek konuşma (static
  `_active`). **Hareket kilitlenmez** (Guide gibi). Sinyaller `talk_started`, `talk_finished`.
- `DialoguePanel` (`dialogue_panel.tscn`, CanvasLayer 17): altta ortada kutu, `terminal_theme.tres`; başlık amber
  `> NAME.exe`, sayaç `[2/3]`, gövde yeşil 18 pt outline'lı, arka plan 0,92 opak; ipucu `[E] next` / `[E] close`.
  Daktilo `chars_per_second` (40); `_process` sadece yazarken. `interact`'i `_input`'ta alır ve işlenmiş sayar (aynı basış
  NPC'yi yeniden başlatmaz): yazıyorsa tamamlar, değilse sonraki satır, son satırda kapatır. API `open(dialogue, lines)`,
  `close()`, `advance()`, `is_open()`, `is_typing()`, `shown_text()`; sinyaller `closed`, `line_shown(index, count)`.
- **ASCII (F2):** panel 2D, `AsciiPost` 3D kare, glyph'e dönmez; ASCII durumuna bakmaz, `toggle_ascii`'yi yemez.
- Yeni konuşan NPC = `.tres` (`Dialogue`) + NPC'de `Interactable` + `DialogueTalker`. `events.gd` değişmedi; Music
  konuşmayı zaten dinliyor (puzzle katmanı).
- Deneme: `npcs/dialogue/dialogue_test.tscn` (hub, Resident üç dallı `test_resident.tres`, Readme tabelası
  `test_sign.tres`, HUD, ASCII; 7/8/9 Memory/Network/Storage'ı tamir edilmiş sayar, F4 ölüm). Test
  `tools/tests/test_dialogue.gd`.

## HUD ve arayüz (8.2)
- Ortak tema: `ui/theme/terminal_theme.tres` (JetBrains Mono, ligatür kapalı, yeşil terminal renkleri). Envanter, HUD ve
  menüler bunu kullanır; renk/boyut değişikliği tek yerden.
- `Hud` (`ui/hud/hud.tscn`, CanvasLayer 5): sadece `Events` sinyalleriyle değişir. `INTEGRITY` barı
  (`player_health_changed`, `player_damaged`'de parlama), XP barı (ilk `xp_changed`'e kadar gizli), orta mesaj
  (`show_message(text)`: checkpoint, level up, bölge tamiri, yeni skill), ölüm ekranı (`player_died` → `player_respawned`).
  Her level sahnesine bir instance konur.
- `AsciiBar` (Label, `ui/hud/ascii_bar.gd`): `title [####....] 56/100`, `set_value`, `flash`, `low_ratio` altı kırmızı;
  `bar_text()` statik.

## Tam zamanında kaçış (x, 17 Ara 2026)
- `PerfectDodge` (Node, `player/perfect_dodge.gd`, `player.tscn`): Dodge state'ine girilince oyuncunun durduğu yere
  hurtbox biçiminde bir "hayalet" Area3D (`top_level`, mask enemy_hitbox) bırakır, `perfect_window` (0,3 sn) açık
  kalır. O sürede bir düşman hitbox'ı oraya çıkarsa (kaçmasaydın vurulacaktın) kaçış kusursuzdur: oyuncu mavi parlar,
  `perfect_dodged(hitbox)` sinyali, `counter_window` (0,9 sn) içinde başlayan sonraki vuruş karşı saldırı
  (`PlayerCombat.attack_started`'a ertelenmiş bağlı, `PlayerStatLink`'in yazdığı son hasar × `counter_damage` 2, itme × 2, hit stop × 2, tek sefer;
  `counter_started`). Test: `tools/tests/test_perfect_dodge.gd` (10/10).
  18 Ara 2026 (x, `x/combat-balance`): ödül büyüdü. Kusursuz kaçışta 0,2 sn ağır çekim (`GameTime.request(0.25, 0.2)`),
  soğuyan her skill'den 1 sn düşülür (`refund_skills`, y'nin `PlayerSkills._cooldowns`'una dışarıdan yazar), karşı
  vuruşun hitbox'ına `AttackPlan.BREAKS_ARMOR` meta'sı konur (sonraki saldırıda ya da Attack'tan çıkınca kalkar).

## Dövüş dengesi (x, 18 Ara 2026, `x/combat-balance`)
- **Ağır saldırı:** `EnemyData.heavy_attack` (+ `heavy_every` 3, `heavy_lunge_speed`). `AttackPlan` (RefCounted,
  `ai/attack_plan.gd`) sıradaki saldırıyı seçer (iki hafif, bir ağır), düşmanın tek hitbox'ına o saldırının hasar,
  itme ve kutu boyunu yazar. Attack state'leri `plan.begin()` / `plan.finish()` çağırır; ağırda `AttackTell.start(t, true)`
  turuncu "!!" gösterir, hitbox açılınca `lunge_impulse` ile ileri atılır. Bug: ısırık 14, hamle 25 (0,6 sn tell, 2,6 m).
  Worm: ısırık 8, sıçrama 14 (2,4 m). Sadece dodge kaçırır.
- **Saldırı zırhı:** düşman Attack state'indeyken vuruş hasar/kan/flaş verir ama saldırıyı kesmez
  (`AttackPlan.staggers(state, hitbox)`; Bug, Worm, Trojan `_on_hurt`). `breaks_armor` meta'lı vuruş (karşı saldırı) keser.
- **Oyuncu:** i-frame 0,5 → 0,35 sn; Idle/Move/Attack'ta yerdeyken vurulunca `Hurt` state (`player/states/hurt.gd`, 0,2 sn,
  girdi yok, saldırı kesilir; `Player.FLINCH_FROM`).
- **Sayılar:** Bug `attack_cooldown` 1,2 → 0,9; `DataExplosion.damage` 12 → 8.
- **Bölge eğrisi:** `RegionDifficulty.data_for(enemy, data)` (`ai/region_difficulty.gd`), Bug/Worm/Trojan `_ready`'de.
  Atadaki bölge düğümünün adına göre StatBlock'a puan ekleyen kopya: Memory 0; Quarantine +1 Integrity; Network +2;
  DeadLink +2 Integrity +1 Power; RecycleBin +3 Integrity +2 Power +1 Clock. `.tres` paylaşılan hâliyle kalır.
- y'nin dosyalarına dokunuldu (x'in onayıyla, "hepsi a"): `bug.gd`, `bug/states/attack.gd`, `worm.gd`,
  `worm/states/attack.gd`, `trojan.gd`, `bug_data.tres`, `worm_data.tres`, testleri `test_bug/worm/trojan`.
  Test: `tools/tests/test_combat_balance.gd` (22/22).
## İlerleme: XP, level, stat (7.2, y, 17 Ara 2026, `y/xp-level`)
- `Progression` (autoload): XP kaynakları `Events.enemy_killed` (düşmanın `xp_reward`), `Events.region_repaired`
  (`region_xp` = 100, her bölge bir kez, `region_xp_delay` 1,5 sn sonra: HUD tek satır, önce "repaired" sonra
  "level up" görünsün) ve `add_xp(n)` (gizli odalar, 7.6 pickup'ları). Eşik `xp_to_next()` = `xp_base` (50) +
  (level-1) × `xp_step` (25): 50, 75, 100... Artan XP taşınır (bir ödülle birden çok level). Her level 1 puan.
  Yayar: `Events.level_up(level)` (her level), `Events.xp_changed(xp, to_next, level)` (ödül başına bir kez).
  HUD bu ikisini zaten dinliyor; HUD'a dokunulmadı.
- Statlar: `stats` = `progression/player_stats.tres`'in kopyası (disk değişmez), oyun boyu aynı nesne (reset sıfırlar,
  yenisini yaratmaz). `spend_point(stat) -> bool` (level puanı; puan yoksa false; ekranı 7.5), `add_bonus(stat)`
  (bedava kalıcı puan, gizli odalar). Değişiklik `stats.changed` ile yayılır.
- Ömür: ölüm/respawn ilerlemeyi silmez; yeni oyun (`GameState.scene_change_started(GAME_SCENE)`) `reset()` eder.
- `PlayerStatLink` (`progression/player_stat_link.gd`): `Progression` her `Player`'a çalışma anında çocuk olarak
  ekler (`node_added` + açılışta zaten ağaçta olan "player" grubu: F6'da autoload ve ana sahne aynı geçişte ağaca
  girer, `node_added` autoload'ın `_ready`'sinden önce geçer). `player.tscn` değişmedi. Etkiler:
  Integrity → `health.max_hp` (+10/puan, fark can olarak da verilir; HUD `PlayerLife` üzerinden duyar),
  Clock → `Player.max_speed` (+%5/puan), Power → `PlayerCombat.attack_started`'ta aktif hitbox'ın hasarı
  `stats.scale_damage(attack.damage)` (+%8/puan; x'in kodu taban hasarı yazmış olur, vuruş sonra gelir).
- **Bilinen eksikler:** takedown hasarı Power ile artmıyor. Clock saldırı hızını etkilemiyor: `PlayerCombat`
  her vuruşta `time_scale`'i 1.0'dan kuruyor ve animatör onu bizden önce okuyor; x `player_combat.gd`'ye
  `attack_speed` (çarpan) ekleyene kadar bekliyor, sonra `PlayerStatLink` onu yazar.
- `StatReward` (`progression/stat_reward.gd`): `source` node'unun `signal_name` sinyali gelince bir kez
  `add_xp(xp)` + `bonus` kez `add_bonus(stat)`, `granted` yayar. Bulmaca kodu ilerlemeyi bilmez.
  `dead_link.tscn/Interactions/StatReward`: `RouterSequence.link_restored` → Clock +1, 60 XP.
  `recycle_bin.tscn/Interactions/StatReward`: `SignatureReward.signature_acquired` → Integrity +1.
- Deneme: `progression/progression_test.tscn` (hub, kukla, HUD, ASCII yok, sol altta stat satırı).
  Test: `tools/tests/test_progression.gd`; F6 durumunu `tools/tests/fixtures/progression_scene_check.tscn`'yi ayrı
  Godot sürecinde ana sahne olarak açarak dener.

## Skill'ler (7.3, y, 17 Ara 2026, `y/skills`)
- Veri `progression/skills/`: `cache_dash.tres`, `ping.tres`, `defrag_sweep.tres` (`SkillData`; cooldown 4 / 8 / 6 sn,
  `unlock_region` memory / network / storage, `required_level` 0) ve vuruşları `*_hit.tres` (`AttackData`, `hit_arc` 360).
  `skill_data.gd` (x) değişmedi.
- Kilit: sadece bölge tamiri. `Progression.is_skill_unlocked(skill)` = `skill.is_unlocked(RegionState.repaired_regions(),
  level)`; ayrı bayrak yok, `RegionState` ile birlikte ölümde kalır, yeni oyunda sıfırlanır. `Progression.skills`
  slot sırası (skill_1/2/3). `RegionState.region_flag_set` gelince `skill_message_delay` (3 sn, gerçek zaman: HUD'da
  önce "repaired", sonra "level up") sonra `Events.skill_unlocked(id)` (sadece yayılır; `events.gd` değişmedi).
- `PlayerSkills` (`progression/player_skills.tscn`, Node3D): `Progression` her `Player`'a çalışma anında ekler
  (`PlayerStatLink` gibi, `player.tscn` değişmedi; Node3D, çünkü etkilerin hitbox'ları oyuncuyla gitmeli).
  `skill_1/2/3`'ü `_unhandled_input`'ta alır. `refusal(skill)`: `&"locked"`, `&"cooldown"`, `&"busy"` (ölü ya da
  state `Attack` / `Takedown` / `Dead`) ya da `&""`. `try_use(skill) -> bool`, `cooldown_left(skill)`. Cooldown oyun
  zamanıyla sayılır (pause ve yavaş çekim uzatır). Sinyaller `skill_used`, `skill_refused(skill, reason)`, `skill_ready`.
  Etkiyi bilmez: `skill`'i eşleşen `SkillEffect` çocuğunun `run()`'ını çağırır.
- `SkillEffect` (`progression/skill_effect.gd`, Node3D): `skill`, `player`, `run()`; `load_attack(hitbox, scale_by_power)`
  (`AttackData` → Hitbox, hasar `stats.scale_damage`), `pulse(hitbox, sn)` (bir kez açılır, her hedefe bir vuruş).
  Yeni skill = `.tres` + `SkillEffect` alt sınıfı + `player_skills.tscn`'de çocuk + `Progression.skills`'e satır.
- `CacheDash`: fare yönüne (`aim_direction_free`) 0,3 sn'de 6 m. Her fizik karesinde `clear_knockback` +
  `apply_knockback` (sabit hız, state'ler kendi hızını sürmeye devam eder). Süre boyunca `make_invulnerable`, gövde
  maskesinden layer 3 (enemy) çıkar, 1 m küre Hitbox açık (15 hasar, Power ile). Ölüm/takedown dash'i bitirir.
  Bilinen sınır: dash bir düşmanın içinde biterse gövde ondan itilerek ayrılır.
- `Ping`: 6 m küre Hitbox 0,12 sn, hasar 1 (Power ile **artmaz**). Sersemletme düşmanın kendi Hit state'i.
  `Events.hit_landed`'de kendi hitbox'unun vurduklarını `HitFlash.flash` ile 3 sn camgöbeği parlatır
  (`TakedownTarget.visual`, yoksa gövde). Perception'a dokunmaz. `CombatChaos`'tan sonra bağlandığı için uzun parlama
  ortak overlay'de baskın kalır. Yerde 6 m'ye büyüyen halka.
- `DefragSweep`: 3 m silindir Hitbox 0,3 sn (tek dönüş, her hedefe bir kez), 20 hasar Power ile. Dönen kol sadece görsel.
- Deneme: `progression/skills_test.tscn` (hub, 2 kukla kuzeyde, 2 Bug doğu/batı, HUD; 7/8/9 sadece Memory/Network/
  Storage'ı tamir edilmiş sayar, stat harcamaz; tamir +100 XP de verir). Test: `tools/tests/test_skills.gd`.
- **x'e bağlı olanlar:** skill animasyonu yok (sadece efekt). ~~HUD cooldown göstergesi~~ ve ~~"> new skill" mesajında
  `display_name`~~ x 17 Ara'da yapıldı (aşağıda).

## Skill 4-5 ve HUD skill şeridi (x, 17 Ara 2026, `x/skills-4-5`)
y'nin yapısına sadece ekleme: `skill_4` (4, gamepad d-pad aşağı) ve `skill_5` (5) input'ları, `PlayerSkills.ACTIONS`
beş eleman, `Progression.skills`'e iki satır, `player_skills.tscn`'ye iki çocuk.
- Kilit level ile: `firewall.tres` / `kill_nine.tres`'te `unlock_region` boş, `required_level` 3 / 5 (`SkillData`'nın
  var olan alanı). `Progression.add_xp` level atlayınca `_announce_level_skills(level)`: bölgesiz ve tam bu level'de
  açılan skiller için `skill_message_delay` sonra `Events.skill_unlocked` (HUD'da "level up"tan sonra).
- `SkillEffect.can_run()` (varsayılan true). `PlayerSkills.refusal` en sonda bakar: false ise `&"no_target"`, cooldown
  başlamaz. Cooldown başlayınca `Events.skill_cooldown_started(id, sn)`, bitince `Events.skill_ready(id)`.
- `Firewall` (skill 4, 12 sn): 2,5 sn `make_invulnerable`; 1,8 m küre Hitbox her 0,5 sn'de 0,1 sn açılır (her açılış
  her hedefe bir vuruş), `firewall_hit.tres`: 1 hasar (Power ile **artmaz**), knockback 9. Değen düşman kendi Hit
  state'iyle itilir, içeri yürüyen 0,5 sn sonra yine itilir. Turuncu yarı saydam küre kabuk (sadece görsel).
- `KillNine` (skill 5, 25 sn): hurtbox layer'ında (7) 3 m küre sorgusu, oyuncunun kendi hurtbox'u hariç, fare
  yönünde 90° koni içindeki **en yakın** hurtbox hedef. Hitbox `top_level` ve 0,1 m: hedefin merkezine taşınıp bir kez
  açılır, yani sadece o vurulur, hasar/knockback/hit stop/`hit_landed` normal yoldan gider. `kill_nine_hit.tres` 40
  (Power ile). Hedefin canı `max_hp`'nin %30'u ve altındaysa hasar = kalan can (infaz, `executed` true);
  `VirusBoss` infaz edilmez, sadece normal vuruşu alır. Hedefin üstünde "kill -9" Label3D yükselip söner.
- `SkillBar` (`ui/hud/skill_bar.tscn/.gd`, HUD'un `Root`'unda ayrı sahne, alt orta): `Progression.skills` sırasıyla
  5 slot. Kilitli `[4 ----]`, hazır `[4 FIREWALL]`, beklerken `[4 FIREWALL 9.8]`. Açılışta kilitleri bir kez okur, sonra
  sadece sinyal: `skill_unlocked`, `skill_cooldown_started`, `skill_ready`. Geri sayım kendi `_process`'inde oyun
  zamanıyla (HUD pause'da durur), `skill_ready` slotu düzeltir. `slot_text(i)` testler için.
- HUD "> new skill: Firewall [4]" yazar (ad + tuş). Kontroller ekranı skill_4/5'i gösterir.
- Deneme: `progression/skills_test.tscn`'de K bir level verir (K×2 Firewall, K×4 Kill -9).
  Test: `tools/tests/test_skills_4_5.gd` (+ `test_skills.gd` slot kontrolü ilk üçe bakar).

## Tab ekranı (7.5, y, 17 Ara 2026, `y/progression-screen`)
- `ProgressionScreen` (`progression/screen/progression_screen.tscn`, CanvasLayer 19, `process_mode` Always): `Progression`
  autoload'u `_ready`'de bir kez çocuk olarak kurar (`screen_scene`); level sahnelerine eklenmez, sahne değişince kalır.
  Level, XP barı (`AsciiBar.bar_text`), `POINTS`, üç stat satırı (`StatRow`) ve skill listesi (`SkillList`). Kutu stili diyalog
  paneliyle aynı değerler (sahnede kendi kopyası), tema `terminal_theme.tres`, yazılar 3 px outline'lı.
- Aç/kapa: `open_progression` (Tab) `_input`'ta (Tab aynı zamanda `ui_focus_next`, GUI önce almasın; butonların
  `focus_mode` None). Açılınca `get_tree().paused = true` (envanter gibi), açıkken `pause` (Esc) ekranı kapatır ve tuşu yer,
  `GameState` PAUSED'a geçmez. `can_open()`: `GameState.current == PLAYING`, ağaç durmuyor (pause menüsü, envanter, harita),
  oyuncu var ve ölü değil. Faz PLAYING'den çıkarsa kendiliğinden gizlenir. API `open() -> bool`, `close()`, `is_open()`;
  sinyaller `opened`, `closed`, `applied(count)`.
- Puan: W/S (ya da oklar) satır seçer, D/→ ya da `[+]` taslağa puan koyar, A/← ya da `[-]` geri alır, Enter ya da `[Apply]`
  `Progression.spend_point()` ile harcar (sonra kalıcı). Taslak `PointDraft` (`point_draft.gd`, RefCounted: `add(stat, unspent)`,
  `remove`, `count`, `total`, `clear`, `apply(progression)`); `Progression`'a geri alma fonksiyonu eklenmedi. Satır önizlemesi
  `stats.duplicate()` üstünde, sayılar `StatBlock` formüllerinden. Puan yoksa `[+]` sönük, klavyede `no points left`.
  Apply'sız kapanış taslağı siler; sonraki açılışta kırmızı `unsaved: n point(s) were not applied...`.
- `SkillList`: `Progression.skills` sırasıyla `[tuş] isim  cooldown Ns  ready` ya da `LOCKED: repair BÖLGE` (bölgesiz
  skill için `LOCKED: level N`); kilit `Progression.is_skill_unlocked()`. Sadece toplam cooldown (kalan süre yok).
  Tuş adları `ControlsList.action_keys()`. Headless testlerde `controls_list` uyarısı görünmüyor; editörde çalıştırınca
  `controls_list.gd:47` uyarısı çıkabilir.
- Yenileme sadece sinyalle ve açıkken: `stats.changed`, `Events.xp_changed`, `level_up`, `skill_unlocked`, açılış.
- **ASCII (F2):** 2D katman, `AsciiPost` 3D kare olduğu için hep üstünde; `toggle_ascii`'yi yemez. Ağaç durduğu için F2
  ekran açıkken çalışmaz.
- Deneme `progression/screen/progression_screen_test.tscn` (hub, HUD, ASCII; K +50 XP, 7/8/9 bölge tamiri, F4 ölüm, sol
  altta oyuncunun gerçek değerleri). Test `tools/tests/test_progression_screen.gd`.

## Pickup'lar (7.6, y, 17 Ara 2026, `y/pickups`)
- `PickupItem` (`world/interactables/pickup_item.gd`, Area3D, layer 8 interactable, mask 2 player): dokununca alınır,
  E yok. `body_entered` bir `Player` ise `_apply(player) -> bool`; `true` ise bir kez alınır (`monitoring` kapanır,
  `collected(player)`, `visual` `vanish_time` (0,25 sn) içinde küçülür, `queue_free`). `false` ise yerinde kalır, bir
  sonraki girişte yeniden dener (üstünde dururken hasar alınca çıkıp girmek gerekir). `@export amount`.
- `XpPickup` (`xp_pickup.tscn`, `pickup.tscn` kristalinden miras, `amount` 20): `Progression.add_xp(amount)`, hep alınır.
- `HealPickup` (`heal_pickup.tscn`, `pickup_heal.tscn` artısından miras, `amount` 25): `player.health.heal(amount)`;
  can doluysa ya da oyuncu ölüyse alınmaz. Can `max_hp`'yi geçmez.
- Yeni sinyal yok: HUD XP'yi `xp_changed`/`level_up`'tan, canı `PlayerLife`'ın `player_health_changed`'inden duyar.
  `events.gd`, `player/`, HUD değişmedi. Yeni tür = `PickupItem` alt sınıfı + görselden miras sahne.
- Bir oyun boyunca tek sefer: alınan silinir, ölüm sahneyi yeniden yüklemez; yeni oyun yükler, pickup'lar geri gelir.
- Yerleşim: memory, network, dead_link, quarantine, recycle_bin sahnelerinde kökte `Pickups` düğümü, her
  `PickupXP*`/`PickupHeal*` marker'ının transform'unda bir pickup (`PickupXP1` → `XpPickup1`); marker'lar yerinde.
  Toplam 6 XP (120 XP), 4 heal. Storage ve Core marker'ları boş (sahneler x'in).
- `DataShard` (7.1) ayrı kalır: E ile alınır, `ShardLock`'a sayılır; sadece görseli `pickup.tscn`.
- Deneme `world/interactables/pickup_test.tscn` (hub, 2 XP + 2 heal, HUD; oyuncu 60 hasarla başlar, K 30 hasar,
  F4 ölüm). Test `tools/tests/test_pickups.gd`.

## Veri (Resource) tipleri (3.4)
Hepsi `.tres` olarak kaydedilir, çalışırken salt okunur. Değişecekse önce `duplicate()`.
- `AttackData` (`combat/attack_data.gd`): damage, knockback, reach, duration, hitbox penceresi
  `active_start`/`active_end` (saniye), combo: `next_attack` + `combo_window`.
  `is_active_at(t)`, `can_chain_at(t)`. Oyuncu ve düşman aynı tipi kullanır.
- `StatBlock` (`progression/stat_block.gd`): puanlar integrity/power/clock + formül
  (`max_hp()`, `damage_multiplier()`, `speed_multiplier()`, `scale_damage()`). Puan
  `add_point(stat)` ile harcanır, `changed` sinyali yayılır.
- `EnemyData` (`enemies/enemy_data.gd`): `stats: StatBlock` (zorluk = daha çok puan),
  `attack: AttackData`, xp_reward, patrol/chase hızı (clock ile ölçeklenir), görüş
  mesafesi/açısı, duyma yarıçapı.
- `SkillData` (`progression/skill_data.gd`): id, isim, açıklama, cooldown, opsiyonel
  `attack`, açılma koşulu `unlock_region` + `required_level`, `is_unlocked()`.

## Sistem olayları (12.16, x, 18 Ara 2026, E2)
- `game.tscn/SystemEvents` (`game/system_events.gd`): `RegionState.region_flag_set`'i dinler. En az 2 bölge tamir
  edilince her yeni tamirden `start_delay` (3 sn) sonra, olayı olmamış **en eski** tamirli bölgede olay başlatır;
  koşu başına en çok `max_events` (2). Veri: `world/events/event_<bölge>.tres` (`SystemEvent`: başlık, shell
  senaryosu, Bug sayısı, XP).
- Olay = bölge terminalinin üstüne `EventConsole` (`world/events/event_console.tscn`, kendi RepairPanel'i, "[E] Fix",
  yanıp sönen alarm) + bölgenin terminale en yakın `BugSpawn*` marker'larında Bug'lar (y'nin `bug.tscn`'i,
  değişiklik yok). Tamir edilmiş terminalin kendi [E]'si kapalı olduğu için aynı ekran "admin konsolu" olur.
  Storage terminali y'nin `StorageInteractions` katmanında: marker'lar bölge adlı düğümden (`Storage/Markers`) bulunur.
- Görevler: Memory "MEMORY LEAK" (`top`, `kill`), Network "PACKET LOSS" (default route, `route`/`ip route`),
  Storage "DISK FULL" (`df -h`, `du -h`, `rm -r`; `protected` yolları root sahipli, `rm` onları "Permission denied" ile reddeder).
  Shell'e `du`/`df` (`commands/disk_commands.gd`), senaryoya `sizes`/`disk_size`, `rm -r` eklendi.
- Bilgi anahtarlı kilit (12.16'nın ikinci yarısı) henüz yok; kesme sırasında ilk kesilen.

## Core kapısı (12.3, x, 18 Ara 2026, bölüm 02)
- `game.tscn/CoreGate` (`world/core_gate/core_gate.tscn`), Hub'ın `CoreGate` marker'ında (0, 0, 15.25), 6 m'lik
  geçidi kapatır. Üç lamba bölgeleri bit olarak gösterir: A = Memory, B = Network, C = Storage (RegionState).
- Mantık başta bağlı değil: [E] Wire devre panelini `world/terminal/circuits/core_chain.tres` ile açar (3 giriş,
  8 satır, iki yuva: G1(A, B), G2(G1, C); doğru cevap AND, AND). Bağlandıktan sonra lambalar 111 olunca kapı
  `SlidingBarrier` ile yere iner ve düşman yürüme haritasında `HubCoreGate` kapısını açar.
- ObjectiveTracker: bütün bölgeler tamirliyken kapı bağlı değilse hedef "Wire the CORE gate" (id `core_gate`),
  sonra "Enter the CORE".


## Gerçek Linux terminali (x, 19 Ara 2026, yol a)
- Terminal ekranı iki arka uçla çalışır: yerleşik simüle shell (`Shell`, her makinede) ve gerçek Linux
  (`world/terminal/linux/`). Docker çalışıyorsa ve senaryo bir container'a sığıyorsa (`DockerLinux.can_run`:
  route, devre, sahte boyut, veritabanı yok; hedefler `killed/missing/exec/ran/solved`) gerçek Linux açılır.
- `DockerLinux.up(scenario)`: düğüm başına bir `alpine:3.20` container (`corrupted-<hostname>`, `--init`),
  root kurulum betiği (kullanıcı, dosyalar ve modları, `protected` root'un, sahte süreçler o kullanıcıyla,
  inatçı olanlar SIGTERM'i yok sayar). Betik base64 ile gider (OS.execute tırnakları bozuyor).
- `LinuxSession`: `OS.execute_with_pipe` ile `docker exec -i -u <user> ... sh`; her satırdan sonra
  `__CW_END__<status>:<cwd>` işareti, ekran prompt'u buradan kurar.
- `hint`, `man`, `commit`, `circuit`, `clear`, `exit` oyunun kalır; `commit` hedefleri gerçek makinede
  test eder (`DockerLinux.check_line`). İpuçlarındaki sahte PID'ler gerçekleriyle değişir.
- Headless çalışmada (testler) kapalı; `CORRUPTED_LINUX=0` oyunda kapatır. Oyun kapanınca container'lar silinir.
- Test: `test_linux_backend.gd` (Docker yoksa container kısmını atlar).
- Docker kurulumu (karar a, 19 Ara): ana menüde `LinuxSetupPanel` Docker'ı arka planda kontrol eder. Yoksa
  "install docker" ve "not now" çıkar (macOS: Homebrew ile Colima + docker CLI ve `colima start`; Windows: winget ile
  Docker Desktop; Linux: sadece adımlar). Duruyorsa "start docker". "Not now" `user://linux.cfg`'de saklanır.
  `DockerSetup.docker()` docker'ı PATH dışında da arar (Finder'dan açılan oyun Homebrew yolunu görmez).
  Test: `test_docker_setup.gd`.

## İpucu kartları ve bölge görevleri (x, 19 Ara 2026, 1a/2a/3a)
- `ClueBook` (statik, `GameState` yeni oyunda temizler): bulunan kartlar. `TerminalScenario.clue_ids` her `hint`'i bir
  karta bağlar; kart yoksa `hint` "Ask the MEMORY EXPERT" der (`clue_source`). `help` ve `man` hep açık.
- `ExpertNPC` fazları: INTRO → QUEST (3 `QuestShard`, her birinin yanında bir Bug) → EXERCISE → DONE. Parçalar bitince
  `command_card`, devre çözülünce `target_card`. Sinyaller: `Events.shard_collected`, `Events.clue_found` (HUD toast).
- `ObjectiveTracker`: parçalar dışarıdayken hedef "Collect data shards (n/3) for the X expert", ok en yakın parçaya.

## Git gibi kayıt (x, 19 Ara 2026, kararlar hepsi a)
- `SaveRepo` (statik, `save/save_repo.gd`): commit'ler (7 haneli hash, mesaj, zaman, parent, snapshot), HEAD,
  `push()` `user://save/repo.json`'a yazar, `checkout(hash)` sonraki oyun sahnesine geri yüklemeyi söyler. Headless
  çalışmada varsayılan dosyaya yazmaz (testler kendi yolunu verir).
- `SaveController` (game.tscn): checkpoint'te "checkpoint: <id>", bölge tamirinde "merge: repair <region>" commit'i;
  sahneden çıkarken commit + push; `restore_hash` varsa açılışta geri yükler. Snapshot: bölgeler, level/XP/puan/stat,
  öğrenilenler, ipucu kartları, uzmanların durumu, olaylar, checkpoint, kalan can hakkı. Düşmanlar ve boss yok, sıfırdan başlar.
- Ana menüde "continue (HEAD xxxxxxx)", duraklat menüsünde "saves (git log)" (`SavesPanel`, seçilen commit'e checkout).
- Tamir PR'ı: shell `commit`'i bölgenin uzmanı bitmemişse PR açar (`RepairTerminal.pr_open`), uzman bitince
  (`Events.expert_finished`) merge olur ve bölge tamir edilir. Toast'lar: `Events.save_committed`, `repair_pr_opened`.

## Devre kurma ve Storage kasa kilidi (12.4, x, 19 Ara 2026, bölüm 03)
- `BuildPuzzle extends CircuitPuzzle` (`world/terminal/build_puzzle.gd`): çizim ve yuva yok; `outputs`, her çıkışın
  hedef sütunu `targets` ({"S": "0110"}), `gate_count`, izinli kapılar `allowed`. `BuildCircuit` (RefCounted)
  kurulan devreyi tutar: alanlar soldan sağa G1 türü, G1 a, G1 b, G2 ..., sonra her çıkışın kaynağı. Bir tel girişten
  ya da önceki kapıdan gelir (döngü yok); NOT yalnız ilk teli kullanır.
- `CircuitScreen` puzzle BuildPuzzle ise `build` ile çalışır: ←/→ alan, ↑/↓ değer, Enter boş alanları adlarıyla
  söyler ya da tabloyu bütün çıkışlarla test eder. Paneli ve LearnedLog'u değişmedi.
- `CircuitLock` (`world/terminal/circuit_lock.gd`): `puzzles`, `switch` (WallSwitch), `panel` (RepairPanel).
  Çözülene kadar şalterin istemi "Wire the lock"; y'nin `WallSwitch`'ine `circuit_lock` export'u eklendi, basınca
  çekmek yerine `open_lock()`. Panel `committed` → çözüldü, `closed` → `switch.pull()`.
- Storage: `storage_interactions.tscn/VaultSwitch` altında `CircuitLock` + kendi `RepairPanel`'i; bulmacalar
  `circuits/storage_half_adder.tres` (2 kapı) ve `storage_full_adder.tres` (5 kapı, 3 giriş). `man adder`.

## Hub üssü (x, 19 Ara 2026)
- x'in isteği: base'e düzgün zemin, duvar ve prop; üç tarz karışık (komuta merkezi, sunucu tapınağı, hurdalık kampı).
- Katı parçalar `world/regions/hub.tscn` `Geometry` altında CSG (yürüme haritası ve çarpışma görür): `Platforms/Dais`
  (CSGPolygon3D spin, 3,4 m → 2,5 m, 0,3 m yüksek, ~20° eğim: kapsül ve düşman basamaksız çıkar), `Walls/ServerColumn`
  + `ColumnCap` (dais üstünde, (8,7, 5); ortası boş kalır, test sahneleri orada dövüşüyor), `Rack1-4` (kuzeydoğu
  duvarı), `Console1-3` (güneydoğu, 140°/153°/166°), `Junk1-6` (güneybatı), `Rib1-8` (açıklıklardan uzak duvar
  kaburgaları), `Patch1-4` (duvar yamaları). Zemin `hub_floor.tres`, panel `hub_panel.tres` (cutout shader).
  23 Ara'da kaldırıldı (y, `y/hub-visuals`): `FirePit` (Storage yolunu kapatıyordu) ve `Patch5` (batı çıkışının
  ağzında duruyordu). Çıkış ağızları tüm genişlikte boş kalır.
- Sadece görüntü: `Dressing` (`HubBase`, `world/props/hub_base.gd`, @tool): zemin derzleri, iki kesik ışık halkası,
  dört çıkışa kablo kanalı, sütun yuvaları (yanıp söner), dönen holo halka + yazılar, konsol ekranlarında ASCII
  yazılar. Hepsi yükleme anında MultiMesh/Label3D olarak kurulur, sahneye kaydedilmez.
- Boş kalması gerekenler: ortadaki 11 × 12 m (x -5..5, z -5..6, test sahneleri), PlayerStart (0, 4), GuideSpot, HelperSpot, CoreGate, dört çıkış, Helper-Guide hattı (z = -5).
  Prop eklerken yürüme haritası yeniden hesaplanır (`world/navigation/bake_navmesh.gd`, y'nin dosyaları). Test:
  `test_hub_base` 9.
- Bilgisayar parçaları (y, 23 Ara 2026, `y/hub-visuals`): CSG kutuları yerinde kalır (çarpışma ve yürüme haritası
  aynı), malzemeleri `world/props/materials/hub/` altında. `TechProps` (`HubTechProps`, `world/props/hub_tech_props.gd`,
  @tool) üstlerine sadece görüntü ekler: `Rack1-4` sunucu rafı (6 slot, aralarında koyu boşluk, solda havalandırma
  yarıkları, sağda 3 grup halinde sırayla yanan camgöbeği/yeşil LED), `Rib1-8` soğutucu (koyu gövde
  `hub_heatsink_base`, 4 dikey parlak kanat, kanatları kesen 3 yatay bakır boru), `Patch1-4` devre kartı (yeşil kart, bakır yollar, çip,
  LED), `Junk1/3/5` bacaklı entegre (IC), `Junk2/4/6` kapasitör (kutuyu saran silindir, havalandırma çarpılı kapak,
  kutup şeridi). `LedPosts` (`HubLedPosts`, `hub_led_posts.gd`): duvar dibinde 2 LED sinyal direği (114° ve 336°,
  14,3 m; her çıkış kenarından 3 m'den uzak, yolda değil), her biri ince StaticBody (layer 1, yürüme haritasında
  kesik), camgöbeği nabız ışığı.
- F2 kuralı "koyu gövde + parlak detay": gövdeler (raf, soğutucu tabanı, çip, kart, kapasitör kılıfı) düşük emission,
  orta parlaklık (1,2-1,6), kendi renginde ve kenar çizgili; detaylar (slot, LED, kanat, bakır, bacak, kapak, şerit)
  parlak (2-2,5). Hub'da rampa yok; duvar dibinden yukarı bakan beyaz şerit halka duvarın üstü (`RingWall/TopTrim`).
- Kule F2: `ServerColumn`/`ColumnCap` kendi malzeme kopyalarını kullanır (`hub_tower.tres` = `chip_body`,
  `hub_tower_cap.tres` = `hub_panel`, görünüş aynı); `ascii_materials.tres`'te `Style_hub_tower` (chip, parlak,
  outline, camgöbeği). Yeni malzemelerin hepsinin ASCII stili var. Test: `test_hub_visuals` 11.

## Sinematikler (x, 19 Ara 2026, kararların hepsi a)
- Veri: `Cutscene` (`cinematics/cutscene.gd`: `id`, `shots`) ve `CutsceneShot` (`duration`, `cam_from/to`,
  `look_from/to`, `fov`, `lines`, `type_speed`, `title`, `black`, `glitch`, `flash`, `light_pulse`, `player`
  keep/hide/spawn, `show_learned`, `in_short`, isteğe bağlı `call_group` + `call_method`). Yeni sinematik = yeni .tres,
  kod gerekmez. `cinematics/intro.tres` (46 sn, kısa hali 14 sn) ve `outro.tres` (39 sn).
- `CinematicDirector` (`cinematics/cinematic_director.gd`, `game.tscn/Cinematics`, grup `cinematics`): kendi
  Camera3D'si, CanvasLayer 60'ta siyah bantlar, terminal logu, başlık, glitch ve flaş. Oynarken oyuncu
  `PROCESS_MODE_DISABLED`, HUD gizli; bitince hepsi geri. Esc (`ui_cancel`/`pause`) `skip_hold` sn basılı = atla.
  Görülenler `user://cinematics.cfg`; görülen sinematik `in_short` çekimlerle oynar. Headless'ta kapalı
  (`run_headless` testte açar).
- Bağlantı: menüden yeni oyun `GameState.pending_intro`'yu açar, `game.gd` intro'yu oynatır (faz INTRO, sonra
  PLAYING); Continue intro'suz başlar. `GameState._on_boss_defeated` önce outro'yu oynatır (faz INTRO), sonra VICTORY.
- 9.2 y'nindi; x'in isteğiyle x yaptı. `INTRO_SCENE` (`res://intro/intro.tscn`) hâlâ öncelikli: o dosya eklenirse
  menü önce onu açar.

## Karakter gelişimi: perkler, level tavanı, görünür güçlenme (x, 19 Ara 2026, kararların hepsi a)
- `PerkBook` (statik, `progression/perks/perk_book.gd`): alınan perkler. Her 2 level'da bir seçim hakkı
  (LV 2, 4, 6, 8, 10); teklif her stat dalının alınmamış en düşük tier'ı (3 seçenek). Liste
  `progression/perks/perks.tres` (`PerkSet` → `PerkData`: id, ad, dal, tier, satır). Etkiler PerkBook'un getter'larında:
  Integrity: Checksum (öldürme +4 can), Redundancy (hayat başına bir ölümcül vuruşta 1 can), Hardened Kernel (hasarın
  %15'i geri). Power: Buffer Overflow (%15 x1,75 kritik), Escalation (kombo adımı başına +%8), Kill Switch (takedown
  eşiği +0,08). Clock: Overclock (dodge sonrası 1,5 sn %25 hız), Cache Hit (skill bekleme %20 kısa), Pipelining
  (vuruş %12 hızlı). Yeni perk = perks.tres satırı + PerkBook/PerkLink'te etkisi.
- `PerkLink` (oyuncuya Progression ekler): öldürme, hasar ve `Player.dodged` ile çalışan perkler. Redundancy,
  `HealthComponent.damaged` sinyalinde canı 1 yapar (take_damage ölümü sinyalden sonra kontrol ediyor).
- Kancalar: `PlayerCombat.attack_speed` (time_scale çarpanı; Clock + Pipelining, `PlayerStatLink.apply` yazar),
  `PlayerStatLink` vuruş hasarını `PerkBook.damage_scale` ile çarpar ve hıza `move_speed()` ekler, `PlayerSkills`
  bekleme süresini `cooldown_scale()` ile çarpar, `TakedownTarget.opens_below()` Power (+%4/puan) ve Kill Switch.
- `Progression.max_level` 10: tavanda XP sayılmaz. `reset()` ve `GameState.reset_run_stats` PerkBook'u temizler,
  SaveController `perks` kaydeder.
- Tab ekranı: `PerkList` (`%Perks`, COMBOS'un altında); seçim varsa 1-2-3 (skill tuşları) seçer
  (`ProgressionScreen.pick_perk`). HUD `StatsHint` önce "[Tab] pick a perk" der.
- Görünür: `LevelGlow` (oyuncuya Progression ekler) level başına +0,12 aura ışığı ve level atlamada kıvılcım halkası +
  flaş; `BladeTrail.level_boost()` izi level'la uzatır ve parlatır (LV 10'da +%80).
- y'nin dosyalarına eklenenler: `autoload/progression.gd` (max_level, PerkLink/LevelGlow eklemek, reset),
  `progression/player_stat_link.gd` (saldırı hızı, perk hasarı ve hızı), `progression/player_skills.gd` (bekleme çarpanı),
  `progression/screen/progression_screen.gd/.tscn` (PERKS bölümü, 1-2-3). Test: `test_perks` 17.

## Terminalde geçmişe kaydırma (x, 19 Ara 2026)
- `ShellScreen.scroll_back`: en yeni satırdan geriye kaç görsel satır. Fare tekerleği (`factor` × 3), touchpad iki
  parmak kaydırma (`InputEventPanGesture`, macOS) ve PageUp/PageDown değiştirir; yazmak ya da yeni çıktı en alta
  döner. `_refresh` `lines_skipped = alt - scroll_back`. Test: `test_shell_panel` 14 (metin kutusu monitör camında kalır).

## Hikaye animasyonu: 2D ASCII intro ve outro (x, 23 Ara 2026, kararların hepsi a)
- İntro ve outro artık oyunun hikayesini anlatan 2D hareketli ASCII paneller: sağlıklı makine,
  e-postayla gelen virüs, Core'dan dışarı yayılma, Memory/Network/Storage'ın tek tek çöküşü,
  son temiz sektörde repair.exe'nin derlenmesi, başlık. Outro: virüsün dağılması, bölgelerin
  iyileşmesi, ekranın öbür yanında tuşa basılması, öğrenilenler, "TO BE CONTINUED".
- Veri: `StoryReel` (id, panels) → `StoryPanel` (duration, scene, lines, type_speed, colour, sfx,
  glitch, in_short). `cinematics/story/intro_story.tres` (76 sn, kısa 24 sn) ve
  `outro_story.tres` (38 sn, kısa 20 sn). Yeni hikaye = yeni .tres.
- Çizim: `StoryArt.render(scene, t)` 72x22 karakterlik bir kare çizer, t panel boyunca 0→1.
  Rastgele yok: aynı t aynı kare. Yeni çizim = `SCENES`'e ad + bir `_<ad>` fonksiyonu.
- Oynatma: `StoryPlayer` (siyah ekran, ortada çizim, altta yazılan anlatıcı satırları, panel
  başında `UiSfx` sesi, panel geçişinde kısa solma, Esc basılı tut = atla). Font boyu pencereye
  göre ayarlanır. `CinematicDirector.intro_story/outro_story` doluysa `play_intro/play_outro`
  3D cutscene yerine onu oynatır (`play_story`): oyuncu donar, HUD gizlenir, bitince geri gelir;
  görülen hikaye kısa kesimle oynar. Boşsa eski 3D cutscene'ler oynar.
- Test: `test_story` 13.

