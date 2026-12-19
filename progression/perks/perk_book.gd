class_name PerkBook
extends RefCounted
## The perks taken this run (x 19 Dec 2026, decisions 1a-4a). Static like ClueBook: no
## autoload. A pick is owed at levels 2, 4, 6, 8 and 10 (PICK_EVERY); each pick offers the
## next untaken perk of every branch. Systems ask the getters below (attack speed, cooldowns,
## takedown threshold, damage), so a perk is just its id in `_taken`.
## GameState.reset_run_stats clears it; SaveController saves `ids()`.

const SET_PATH := "res://progression/perks/perks.tres"
## Levels between picks.
const PICK_EVERY := 2
## Overclock: seconds of extra move speed after a dodge, and how much.
const OVERCLOCK_SECONDS := 1.5
const OVERCLOCK_SPEED := 1.25

static var _taken: Array[StringName] = []
static var _set: Array[PerkData] = []
## Ticks (ms) until which Overclock's speed lasts.
static var overclock_until_ms: int = -100000


## Every perk, branch by branch in tier order.
static func all() -> Array[PerkData]:
	if _set.is_empty():
		var res := load(SET_PATH) as PerkSet
		if res:
			_set.assign(res.perks)
	return _set


static func find(id: StringName) -> PerkData:
	for perk in all():
		if perk.id == id:
			return perk
	return null


static func has(id: StringName) -> bool:
	return id in _taken


static func ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for id in _taken:
		out.append(String(id))
	return out


static func count() -> int:
	return _taken.size()


## Picks earned by `level` (one every PICK_EVERY levels) that are not taken yet.
static func picks_owed(level: int) -> int:
	return maxi(level / PICK_EVERY - _taken.size(), 0)


## What a pick offers now: the lowest-tier untaken perk of each branch.
static func offers() -> Array[PerkData]:
	var out: Array[PerkData] = []
	for branch in [StatBlock.Stat.INTEGRITY, StatBlock.Stat.POWER, StatBlock.Stat.CLOCK]:
		var best: PerkData = null
		for perk in all():
			if perk.branch == branch and not has(perk.id) and (best == null or perk.tier < best.tier):
				best = perk
		if best:
			out.append(best)
	return out


## Takes `id` when a pick is owed at `level` and it is on offer. False otherwise.
static func pick(id: StringName, level: int) -> bool:
	if picks_owed(level) <= 0:
		return false
	for perk in offers():
		if perk.id == id:
			_taken.append(id)
			return true
	return false


static func clear() -> void:
	_taken.clear()
	overclock_until_ms = -100000


static func restore(saved: Array) -> void:
	_taken.clear()
	for id in saved:
		if find(StringName(id)):
			_taken.append(StringName(id))


# --- What the perks do: every system asks here. ---


## Pipelining: hits play 12% faster (on top of Clock's own share).
static func attack_speed() -> float:
	return 1.12 if has(&"pipelining") else 1.0


## Overclock: faster for a moment after a dodge.
static func move_speed() -> float:
	return OVERCLOCK_SPEED if Time.get_ticks_msec() < overclock_until_ms else 1.0


## Cache Hit: skill cooldowns 20% shorter.
static func cooldown_scale() -> float:
	return 0.8 if has(&"cache_hit") else 1.0


## Takedown window opens earlier with Power (+4% of the base per point) and Kill Switch.
static func takedown_threshold(base: float, power: int) -> float:
	var value := base * (1.0 + 0.04 * power) + (0.08 if has(&"kill_switch") else 0.0)
	return minf(value, 0.6)


## Buffer Overflow: 15% of hits crit for x1.75. Escalation: +8% per step into a combo.
static func damage_scale(combo_step: int, roll: float) -> float:
	var scale := 1.0
	if has(&"buffer_overflow") and roll < 0.15:
		scale *= 1.75
	if has(&"escalation"):
		scale *= 1.0 + 0.08 * maxi(combo_step - 1, 0)
	return scale
