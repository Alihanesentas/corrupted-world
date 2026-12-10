# Mimari sözleşmeler

x ve y paralel çalışabilsin diye ortak kurallar. Değiştirmeden önce diğer kişiye haber ver.
Kurulum Aşama 0'da yapılır. Kimin neye sahip olduğu sadece `.claude/tasks.md`'de yazar.

## Klasör yapısı (repo kökü = Godot projesi)
```
project.godot
autoload/        events.gd, game_state.gd
components/      health_component.gd, hitbox.gd, hurtbox.gd, state_machine.gd, state.gd
player/          player.tscn, player.gd, states/  (oyuncu artık samuray değil, 9 Ara 2026)
camera/          camera_rig.tscn, camera_rig.gd
combat/          combo_data.gd, attacks/*.tres
progression/     stats.gd, skill_data.gd, skills/*.tres
rendering/       ascii/ascii.gdshader, vfx/
ai/              perception.gd, navigation.gd, alert_bus.gd
enemies/         bug/, worm/, trojan/, virus_boss/
npcs/            helper/, guide/, residents/, dialogue/
world/           world.tscn, regions/, interactables/, props/ (decor pieces + materials/)
ui/              hud/, menus/, world_ui/
intro/           intro.tscn
audio/           music/, sfx/, buses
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
- `GameState` (`autoload/game_state.gd`): oyun durumu (MENU, INTRO, PLAYING, PAUSED,
  GAME_OVER, VICTORY), bölge/görev bayrakları, sahne geçişleri.

### Başlangıç sinyalleri (`Events`)
```gdscript
signal player_damaged(current_hp: int, max_hp: int)
signal player_died
signal enemy_killed(enemy_id: StringName, xp: int, position: Vector3)
signal noise_emitted(position: Vector3, radius: float, source: Node3D)  # hearing
signal xp_changed(current: int, to_next: int, level: int)
signal level_up(new_level: int)
signal skill_unlocked(skill_id: StringName)
signal region_repaired(region_id: StringName)   # &"memory", &"network", &"storage"
signal dialogue_started(npc_id: StringName)
signal dialogue_finished(npc_id: StringName)
signal boss_defeated
```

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

Line-of-sight raycast maskesi: `world | player` (1 + 2).

## Group'lar
`player`, `enemy`, `npc`, `interactable`.

## Ortak component'ler (Aşama 3)
- `HealthComponent` (Node): `@export max_hp`, `take_damage(amount, source)`,
  sinyaller `damaged(current, max)`, `died`.
- `Hitbox` (Area3D): `@export damage`, `@export knockback`. Aktif/pasif açılıp kapanır.
- `Hurtbox` (Area3D): Hitbox girince sahibinin `HealthComponent`'ine iletir,
  sinyal `hit(hitbox)`.

## Input Map action'ları
`move_forward`, `move_back`, `move_left`, `move_right`, `jump`, `attack_light`,
`attack_heavy`, `dodge`, `repair`, `interact`, `skill_1`, `skill_2`, `skill_3`,
`zoom_in`, `zoom_out`, `pause`, `open_progression`.

## Veri (Resource) tipleri
- `EnemyData`: hp, hız, görüş açısı/mesafesi, duyma yarıçapı, saldırı hasarı, xp.
- `AttackData`: hasar, süre, hitbox aktif penceresi, combo sonraki adım.
- `SkillData`: id, isim, açıklama, cooldown, açılma koşulu.
- `StatBlock`: integrity (HP), power (hasar), clock (hız).
