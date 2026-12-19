extends "res://scripts/games/game_base.gd"
## Katzen-Alarm im All: Oben marschiert eine Horde Katzen, Pudding sitzt unten und schießt mit
## Pudding-Schüsselchen. Katzen spucken Haarknäuel. Ab und zu schwebt Kater Kuno mit Krone
## vorbei (Bonus). Maus = zielen, Klick oder Leertaste = Pudding werfen. 3 Leben, Wellen.

const COLS := 8
const ROWS := 4
const CELL := Vector2(42.0, 34.0)
const ROW_KINDS := ["orange", "black", "grey", "grey"]
const ROW_POINTS := [30, 20, 10, 10]
const SHOT_SPEED := 560.0
const SHOT_COOLDOWN := 0.33

var _arena := Rect2()
var _sky: Node2D
var _cats: Array[Dictionary] = []
var _cat_tex := {}
var _shots: Array[Sprite2D] = []
var _balls: Array[Dictionary] = []
var _dir := 1.0
var _step_t := 0.0
var _anim := 0
var _cooldown := 0.0
var _hurt := 0.0
var _wave := 0
var _boss: Dictionary = {}
var _boss_t := 0.0
var _star_pts: PackedVector2Array
var _star_phase: PackedFloat32Array
var _clock := 0.0


func _game_prepare() -> void:
	title = "Katzen-Alarm im All"
	hint = "Maus = zielen  ·  Klick oder Leertaste = Pudding werfen"
	lives = 3
	var w := minf(660.0, bounds.size.x - 40.0)
	var h := minf(520.0, ground_y - bounds.position.y - 20.0)
	_arena = Rect2(bounds.end.x - w - 30.0, ground_y - h, w, h + 6.0)
	for k in ["grey", "black", "orange"]:
		_cat_tex[k] = frames("cat_" + k, 3)
	_sky = Node2D.new()
	_sky.z_index = -2
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	for i in 70:
		_star_pts.append(Vector2(randf_range(_arena.position.x + 6, _arena.end.x - 6), randf_range(_arena.position.y + 6, _arena.end.y - 40)))
		_star_phase.append(randf() * TAU)
	dog.position = Vector2(_arena.get_center().x, ground_y)
	_spawn_wave()
	_boss_t = randf_range(12.0, 20.0)


func _draw_sky() -> void:
	var r := _arena
	_sky.draw_rect(r.grow(3.0), Color8(112, 62, 30))
	_sky.draw_rect(r, Color8(28, 22, 58, 235))
	_sky.draw_rect(Rect2(r.position.x, r.end.y - 40.0, r.size.x, 40.0), Color8(44, 34, 84, 235))
	for i in _star_pts.size():
		var a := 0.35 + 0.65 * absf(sin(_clock * 1.6 + _star_phase[i]))
		var c := Color(1.0, 0.95, 0.75, a)
		_sky.draw_rect(Rect2(_star_pts[i], Vector2(1.5, 1.5)), c)
		if i % 9 == 0:
			_sky.draw_rect(Rect2(_star_pts[i] + Vector2(-1.5, 0), Vector2(4.5, 1.5)), Color(c, a * 0.5))
			_sky.draw_rect(Rect2(_star_pts[i] + Vector2(0, -1.5), Vector2(1.5, 4.5)), Color(c, a * 0.5))
	# kleiner Mond
	var m := Vector2(r.position.x + 40.0, r.position.y + 40.0)
	_sky.draw_circle(m, 14.0, Color8(255, 238, 168))
	_sky.draw_circle(m + Vector2(5, -3), 3.0, Color8(238, 214, 140))
	_sky.draw_circle(m + Vector2(-4, 5), 2.0, Color8(238, 214, 140))


func _spawn_wave() -> void:
	_wave += 1
	var left := _arena.position.x + 30.0
	var top := _arena.position.y + 46.0 + minf(float(_wave - 1) * 10.0, 60.0)
	for r in ROWS:
		for c in COLS:
			var kind: String = ROW_KINDS[r]
			var s := sprite(_cat_tex[kind][0], Vector2(left + c * CELL.x, top + r * CELL.y))
			s.z_index = 2
			_cats.append({"s": s, "kind": kind, "pts": ROW_POINTS[r], "hiss": 0.0})
	_dir = 1.0
	if _wave > 1:
		popup("Welle %d!" % _wave, _arena.get_center(), Color8(255, 214, 64))


func _game_idle(delta: float) -> void:
	_clock += delta
	_sky.queue_redraw()
	dog_move(dog.position.x, 0.0, delta, "aim")


func _game_update(delta: float) -> void:
	_clock += delta
	_sky.queue_redraw()
	_cooldown -= delta
	_hurt -= delta

	# Pudding folgt der Maus, sitzt und schaut nach oben
	var tx := clampf(mouse().x, _arena.position.x + 18.0, _arena.end.x - 18.0)
	dog_move(tx, 620.0, delta, "aim")
	dog.visible = _hurt <= 0.0 or int(_hurt * 12.0) % 2 == 0
	if main.left_down() or Input.is_key_pressed(KEY_SPACE):
		_shoot()

	_march(delta)
	_move_shots(delta)
	_move_balls(delta)
	_update_boss(delta)
	main.hud.set_info(score, -1.0, lives, main.record_for("cats"), "Welle %d" % _wave)


func _march(delta: float) -> void:
	if _cats.is_empty():
		_spawn_wave()
		return
	# je weniger Katzen, desto flotter
	var interval := lerpf(0.08, 0.6, float(_cats.size()) / float(COLS * ROWS)) / (1.0 + (_wave - 1) * 0.15)
	_step_t -= delta
	for c in _cats:
		if c["hiss"] > 0.0:
			c["hiss"] -= delta
			(c["s"] as Sprite2D).texture = _cat_tex[c["kind"]][2]
	if _step_t > 0.0:
		return
	_step_t = interval
	_anim = 1 - _anim
	var lo := INF
	var hi := -INF
	for c in _cats:
		lo = minf(lo, c["s"].position.x)
		hi = maxf(hi, c["s"].position.x)
	var down := false
	if (_dir > 0.0 and hi + 8.0 + 16.0 > _arena.end.x) or (_dir < 0.0 and lo - 8.0 - 16.0 < _arena.position.x):
		_dir = -_dir
		down = true
	for c in _cats:
		var s: Sprite2D = c["s"]
		if down:
			s.position.y += 14.0
		else:
			s.position.x += 8.0 * _dir
		if c["hiss"] <= 0.0:
			s.texture = _cat_tex[c["kind"]][_anim]
		if s.position.y > ground_y - 70.0:
			lives = 0
			_lose("Die Katzen sind gelandet!")
			return
	# Haarknäuel: eine zufällige Katze aus der untersten Reihe ihrer Spalte
	if randf() < 0.28 + _wave * 0.04 and _balls.size() < 3 + _wave:
		var shooter: Dictionary = _cats[randi() % _cats.size()]
		for c in _cats:
			if absf(c["s"].position.x - shooter["s"].position.x) < 4.0 and c["s"].position.y > shooter["s"].position.y:
				shooter = c
		shooter["hiss"] = 0.35
		var b := sprite(tex("hairball_0"), shooter["s"].position + Vector2(0, 14))
		_balls.append({"s": b, "v": randf_range(150.0, 190.0) + _wave * 12.0})


func _shoot() -> void:
	if _cooldown > 0.0 or _shots.size() >= 3:
		return
	_cooldown = SHOT_COOLDOWN
	var s := sprite(tex("pudding_0"), dog.position + Vector2(4.0 * dog.direction, -44.0))
	s.z_index = 3
	_shots.append(s)
	dog_special("shoot", 0.25)


func _move_shots(delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var s := _shots[i]
		s.position.y -= SHOT_SPEED * delta
		s.texture = tex("pudding_%d" % (int(_clock * 12.0) % 2))
		var hit := false
		for j in range(_cats.size() - 1, -1, -1):
			var c: Dictionary = _cats[j]
			if (c["s"] as Sprite2D).position.distance_to(s.position) < 16.0:
				_hit_cat(c)
				_cats.remove_at(j)
				hit = true
				break
		if not hit and not _boss.is_empty() and (_boss["s"] as Sprite2D).position.distance_to(s.position) < 26.0:
			_hit_boss()
			hit = true
		if hit or s.position.y < _arena.position.y + 4.0:
			if not hit:
				fx([tex("pudding_1")], s.position, 0.25, Vector2.ZERO, 0.0, 0.0)
			s.queue_free()
			_shots.remove_at(i)


func _hit_cat(c: Dictionary) -> void:
	var s: Sprite2D = c["s"]
	score += int(c["pts"])
	poof(s.position)
	stars(s.position, 3)
	popup("+%d" % c["pts"], s.position, Color8(255, 214, 64))
	s.queue_free()


func _move_balls(delta: float) -> void:
	var mouth: Vector2 = dog.position + Vector2(0, -22)
	for i in range(_balls.size() - 1, -1, -1):
		var b: Dictionary = _balls[i]
		var s: Sprite2D = b["s"]
		s.position.y += b["v"] * delta
		s.texture = tex("hairball_%d" % (int(_clock * 8.0 + i) % 3))
		if _hurt <= 0.0 and absf(s.position.x - mouth.x) < 16.0 and absf(s.position.y - mouth.y) < 22.0:
			s.queue_free()
			_balls.remove_at(i)
			_ouch()
			continue
		if s.position.y > ground_y - 4.0:
			poof(s.position)
			s.queue_free()
			_balls.remove_at(i)


func _ouch() -> void:
	lives -= 1
	_hurt = 1.6
	dog_special("dizzy", 0.8)
	stars(dog.position + Vector2(0, -50), 4)
	popup("Igitt, Haare!", dog.position + Vector2(0, -30), Color8(170, 160, 190))
	if lives <= 0:
		_lose("Zu viele Haarknäuel.")


func _update_boss(delta: float) -> void:
	if _boss.is_empty():
		_boss_t -= delta
		if _boss_t <= 0.0:
			var from_left := randf() < 0.5
			var s := sprite(tex("boss_0"), Vector2(_arena.position.x - 20.0 if from_left else _arena.end.x + 20.0,
				_arena.position.y + 22.0))
			s.z_index = 2
			_boss = {"s": s, "dir": 1.0 if from_left else -1.0, "t": 0.0}
		return
	var s: Sprite2D = _boss["s"]
	_boss["t"] += delta
	s.position.x += 110.0 * _boss["dir"] * delta
	s.position.y = _arena.position.y + 22.0 + sin(_boss["t"] * 4.0) * 3.0
	s.texture = tex("boss_%d" % (int(_boss["t"] * 3.0) % 2))
	s.visible = s.position.x > _arena.position.x - 10.0 and s.position.x < _arena.end.x + 10.0
	if (_boss["dir"] > 0.0 and s.position.x > _arena.end.x + 30.0) or (_boss["dir"] < 0.0 and s.position.x < _arena.position.x - 30.0):
		s.queue_free()
		_boss = {}
		_boss_t = randf_range(15.0, 25.0)


func _hit_boss() -> void:
	var s: Sprite2D = _boss["s"]
	score += 100
	poof(s.position)
	stars(s.position, 8)
	hearts(dog.position + Vector2(0, -50), 2)
	popup("+100  Kater Kuno!", s.position, Color8(255, 150, 60))
	s.queue_free()
	_boss = {}
	_boss_t = randf_range(18.0, 28.0)


func _lose(text: String) -> void:
	for c in _cats:
		(c["s"] as Sprite2D).texture = _cat_tex[c["kind"]][2]
	dog.visible = true
	finish(text)


func _game_click(_pos: Vector2, pressed: bool) -> void:
	if pressed:
		_shoot()


func _game_key(event: InputEventKey) -> void:
	if event.pressed and event.keycode == KEY_SPACE:
		_shoot()


func _game_after(delta: float) -> void:
	_clock += delta
	_sky.queue_redraw()
	dog_move(dog.position.x, 0.0, delta, "sad" if lives <= 0 else "cheer")
	for b in _balls:
		(b["s"] as Sprite2D).position.y += 120.0 * delta
	for s in _shots:
		s.position.y -= SHOT_SPEED * delta
