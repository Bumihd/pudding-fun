extends "res://scripts/games/game_base.gd"
## Ball werfen: Ball packen, schwungvoll loslassen. Der Ball springt über Boden, Ränder und
## Fensterkanten, Pudding rennt hinterher und schnappt ihn. Fang in der Luft und weite Würfe
## geben mehr Punkte. Danach bringt er den Ball zurück und legt ihn dir hin.

const DURATION := 60.0
const BALL_R := 6.0
const BOUNCE := 0.62
const DOG_SPEED := 430.0

var _ball: Sprite2D
var _vel := Vector2.ZERO
var _phase := "ready"           # ready | held | flying | caught | return
var _bounced := false
var _throw_from := Vector2.ZERO
var _drag_prev := Vector2.ZERO
var _drag_vel := Vector2.ZERO
var _phase_t := 0.0
var _arrow: Line2D


func _game_prepare() -> void:
	title = "Ball werfen"
	hint = "Ball packen, Schwung holen, loslassen"
	time_left = DURATION
	_ball = sprite(tex("item_ball"), Vector2.ZERO)
	_ball.z_index = 3
	_arrow = Line2D.new()
	_arrow.width = 2.0
	_arrow.default_color = Color(1.0, 0.55, 0.3, 0.6)
	add_child(_arrow)
	_place_ball_before_dog()


func _place_ball_before_dog() -> void:
	_phase = "ready"
	_vel = Vector2.ZERO
	_ball.position = Vector2(clampf(dog.position.x - 34.0 * dog.direction, bounds.position.x + 30.0,
		bounds.end.x - 30.0), ground_y - BALL_R)
	_ball.visible = true


func _game_idle(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "sit")


func _game_update(delta: float) -> void:
	_phase_t += delta
	match _phase:
		"ready":
			dog_move(dog.position.x, 0.0, delta, "sit")
			dog.direction = signf(_ball.position.x - dog.position.x) if absf(_ball.position.x - dog.position.x) > 4.0 else dog.direction
			_ball.position.y = ground_y - BALL_R - absf(sin(_phase_t * 4.0)) * 2.0   # wippt einladend
		"held":
			var m := mouse()
			_drag_vel = _drag_vel.lerp((m - _drag_prev) / maxf(delta, 0.001), 0.35)
			_drag_prev = m
			_ball.position = m
			_arrow.points = PackedVector2Array([m, m + _drag_vel.limit_length(900.0) * 0.12])
			dog_move(dog.position.x, 0.0, delta, "beg")      # Glitzeraugen, will den Ball
			if not main.left_down():
				_throw()
		"flying":
			_fly(delta)
			_chase(delta)
		"caught":
			_ball.position = dog_mouth() + Vector2(2.0 * dog.direction, 4.0)
			dog_move(dog.position.x, 0.0, delta, "ball")
			if _phase_t > 0.9:
				_phase = "return"
				_phase_t = 0.0
		"return":
			var target := clampf(mouse().x, bounds.position.x + 40.0, bounds.end.x - 40.0)
			var sp := dog_move(target, 260.0, delta)
			_ball.position = dog_mouth() + Vector2(2.0 * dog.direction, 4.0)
			if absf(target - dog.position.x) < 6.0 or _phase_t > 3.0:
				_place_ball_before_dog()
				hearts(dog.position + Vector2(0, -50), 1)
			elif absf(sp) > 20.0:
				pass
	main.hud.set_info(score, time_left, -1, main.record_for("ball"))


func _throw() -> void:
	_arrow.points = PackedVector2Array()
	_vel = _drag_vel.limit_length(1500.0)
	if _vel.length() < 60.0:       # nur fallen gelassen
		_vel = Vector2(randf_range(-40, 40), 0)
	_phase = "flying"
	_phase_t = 0.0
	_bounced = false
	_throw_from = dog.position
	dog_special("bark", 0.35)


func _fly(delta: float) -> void:
	var prev := _ball.position
	_vel.y += GRAVITY * 0.8 * delta
	_ball.position += _vel * delta
	_ball.rotation += _vel.x * delta * 0.05
	# Bildschirmränder
	if _ball.position.x < bounds.position.x + BALL_R:
		_ball.position.x = bounds.position.x + BALL_R
		_vel.x = absf(_vel.x) * BOUNCE
	elif _ball.position.x > bounds.end.x - BALL_R:
		_ball.position.x = bounds.end.x - BALL_R
		_vel.x = -absf(_vel.x) * BOUNCE
	if _ball.position.y < bounds.position.y + BALL_R:
		_ball.position.y = bounds.position.y + BALL_R
		_vel.y = absf(_vel.y) * 0.5
	# Fensterkanten (nur von oben)
	if _vel.y > 0.0:
		for p in dog.platforms:
			var y: float = p["y"]
			if prev.y + BALL_R <= y and _ball.position.y + BALL_R >= y and _ball.position.x >= p["x1"] and _ball.position.x <= p["x2"]:
				_bounce_at(y)
				break
	if _ball.position.y >= ground_y - BALL_R:
		_bounce_at(ground_y)


func _bounce_at(y: float) -> void:
	_ball.position.y = y - BALL_R
	if absf(_vel.y) > 120.0:
		_bounced = true
		stars(_ball.position + Vector2(0, BALL_R), 2)
	_vel.y = -absf(_vel.y) * BOUNCE
	_vel.x *= 0.86
	if absf(_vel.y) < 60.0:
		_vel.y = 0.0
		_vel.x *= 0.9


func _chase(delta: float) -> void:
	var b := _ball.position
	var lead := b.x + _vel.x * 0.25
	dog_move(lead, DOG_SPEED, delta)
	var dx := absf(b.x - dog.position.x)
	var above := ground_y - b.y
	# Springen, wenn der Ball über ihm erreichbar herunterkommt
	if not dog_air and dx < 70.0 and above > 50.0 and above < 230.0 and _vel.y > -150.0:
		dog_jump(clampf(sqrt(2.0 * GRAVITY * maxf(above - 30.0, 10.0)) + 40.0, 420.0, 860.0))
	if dog_reach(b) < 16.0 and _phase_t > 0.15:
		_catch()


func _catch() -> void:
	var dist := absf(_ball.position.x - _throw_from.x)
	var pts := 1 + int(dist / 250.0)
	var air := not _bounced
	if air:
		pts += 3
	score += pts
	_phase = "caught"
	_phase_t = 0.0
	dog_special("catch", 0.4)
	hearts(_ball.position, 3 if air else 2)
	popup("+%d%s" % [pts, "  Luftfang!" if air else ""], _ball.position)


func _game_click(pos: Vector2, pressed: bool) -> void:
	if pressed and _phase == "ready" and pos.distance_to(_ball.position) < 28.0:
		_phase = "held"
		_drag_prev = pos
		_drag_vel = Vector2.ZERO
	elif not pressed and _phase == "held":
		_throw()


func _game_timeout() -> void:
	_arrow.points = PackedVector2Array()
	finish()


func _game_after(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "cheer")
