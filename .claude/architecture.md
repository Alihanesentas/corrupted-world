# Mimari sözleşmeler

x ve y paralel çalışabilsin diye ortak kurallar. Değiştirmeden önce diğer kişiye haber ver.
İlk kurulumu x yapar (görev X0). y bu dosyadaki isimlere güvenerek kendi tarafına başlayabilir.

## Klasör yapısı (repo kökü = Godot projesi)
```
project.godot
autoload/        events.gd, game_state.gd
components/      health_component.gd, hitbox.gd, hurtbox.gd   (ortak)
player/          samurai.tscn, samurai.gd, states/            (x)
camera/          camera_rig.tscn, camera_rig.gd                (x)
combat/          combo_data.gd, attacks/*.tres                 (x)
progression/     stats.gd, skill_data.gd, skills/*.tres        (x)
rendering/       ascii/ascii.gdshader, vfx/                    (x)
ai/              state_machine.gd, state.gd, perception.gd, alert_bus.gd   (y)
enemies/         bug/, worm/, trojan/  (y)   virus_boss/ (x)
npcs/            helper/, guide/, residents/, dialogue/        (y)
world/           world.tscn, regions/, interactables/          (y)
ui/              hud/, menus/ (x)   world_ui/ (y)
intro/           intro.tscn                                    (y)
audio/           music/, sfx/, buses                           (herkes)
assets/          models/, textures/, fonts/, CREDITS.md        (herkes)
pres/            sunum dosyaları (bkz. CLAUDE.md)
docs/            tasarım dokümanları
```

## Autoload'lar
- `Events` (`autoload/events.gd`): global sinyal otobüsü. Sadece ekleme yapılır.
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

## Ortak component'ler (x, X0'da yazar)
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
- `EnemyData` (y): hp, hız, görüş açısı/mesafesi, duyma yarıçapı, saldırı hasarı, xp.
- `AttackData` (x): hasar, süre, hitbox aktif penceresi, combo sonraki adım.
- `SkillData` (x): id, isim, açıklama, cooldown, açılma koşulu.
- `StatBlock` (x): integrity (HP), power (hasar), clock (hız).
