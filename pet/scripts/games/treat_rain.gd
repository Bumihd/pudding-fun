extends "res://scripts/games/game_base.gd"
## Leckerli-Regen: Von oben fallen Leckerli, Pudding folgt der Maus und fängt sie.
## Klick = Sprung (in der Luft gefangen gibt einen Bonus). Socken bringen Minuspunkte.

const DURATION := 45.0
const CATCH_RADIUS := 24.0
const ITEMS := {
	"bone":    {"points": 1, "weight": 5},
	"cookie":  {"points": 1, "weight": 5},
	"sausage": {"points": 2, "weight": 3},
	"heart":   {"points": 3, "weight": 1},
	"sock":    {"points": -2, "weight": 2},
}

var _items: Array[Dictionary] = []
var _spawn := 0.0
var _elapsed := 0.0
var _streak := 0
var _arena := Vector2.ZERO          # x-Bereich, in dem es regnet


func _game_prepare() -> void:
	title = "Leckerli-Regen"
	hint = "Maus führt Pudding  ·  Klick = Sprung  ·  Socken meiden!"
	time_left = DURATION
	var w := minf(900.0, bounds.size.x - 60.0)
	_arena = Vector2(bounds.end.x - w - 20.0, bounds.end.x - 30.0)
	dog.position = Vector2(clampf(dog.position.x, _arena.x, _arena.y), ground_y)


func _game_idle(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "sit")


func _game_update(delta: float) -> void:
	_elapsed += delta
	var tx := clampf(mouse().x, _arena.x, _arena.y)
	dog_move(tx, 520.0 + _elapsed * 4.0, delta)

	_spawn -= delta
	if _spawn <= 0.0:
		_spawn = lerpf(0.75, 0.32, _elapsed / DURATION) * randf_range(0.7, 1.3)
		_drop_item()

	var mouth := dog_mouth()
	for i in range(_items.size() - 1, -1, -1):
		var it: Dictionary = _items[i]
		var s: Sprite2D = it["s"]
		if it["landed"]:
			it["t"] += delta
			s.modulate.a = 1.0 - it["t"] / 0.8
			if it["t"] >= 0.8:
				s.queue_free()
				_items.remove_at(i)
			continue
		it["v"] += 220.0 * delta
		var prev_y := s.position.y
		s.position.y += it["v"] * delta
		s.position.x += sin(_elapsed * 3.0 + it["phase"]) * 12.0 * delta
		s.rotation = sin(_elapsed * 5.0 + it["phase"]) * 0.25
		# schnell fallende Leckerli können in einem Bild an der Schnauze vorbeirutschen:
		# deshalb zählt, ob sie das Maul-Band in diesem Bild durchquert haben
		var crossed := prev_y <= mouth.y + 12.0 and s.position.y >= mouth.y - 12.0
		if (crossed and absf(s.position.x - mouth.x) < CATCH_RADIUS) or dog_reach(s.position) < 14.0:
			_catch(it)
			s.queue_free()
			_items.remove_at(i)
		elif s.position.y >= ground_y - 4.0:
			s.position.y = ground_y - 4.0
			it["landed"] = true
			if it["kind"] != "sock":
				_streak = 0
	main.hud.set_info(score, time_left, -1, main.record_for("treats"), ("Serie %d" % _streak) if _streak >= 3 else "")


func _drop_item() -> void:
	var total := 0
	for k in ITEMS:
		total += int(ITEMS[k]["weight"])
	var r := randi() % total
	var kind := "bone"
	for k in ITEMS:
		r -= int(ITEMS[k]["weight"])
		if r < 0:
			kind = k
			break
	var s := sprite(tex(kind), Vector2(randf_range(_arena.x, _arena.y), bounds.position.y - 10.0))
	_items.append({"s": s, "kind": kind, "v": randf_range(60.0, 120.0) + _elapsed * 3.0,
		"phase": randf() * TAU, "landed": false, "t": 0.0})


func _catch(it: Dictionary) -> void:
	var pts: int = ITEMS[it["kind"]]["points"]
	var pos: Vector2 = (it["s"] as Sprite2D).position
	if pts < 0:
		_streak = 0
		score = maxi(0, score + pts)
		dog_special("dizzy", 0.7)
		poof(pos)
		popup("%d  Socke!" % pts, pos, Color8(110, 150, 220))
		return
	_streak += 1
	if dog_air:
		pts += 1
	if _streak >= 5:
		pts += 1
	score += pts
	dog_special("catch", 0.32)
	if it["kind"] == "heart" or _streak % 5 == 0:
		hearts(pos, 3)
	else:
		stars(pos, 3)
	popup("+%d%s" % [pts, "  Luftschnapper!" if dog_air else ""], pos)


func _game_click(_pos: Vector2, pressed: bool) -> void:
	if pressed:
		dog_jump(600.0)


func _game_key(event: InputEventKey) -> void:
	if event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
		dog_jump(600.0)


func _game_after(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "cheer")
