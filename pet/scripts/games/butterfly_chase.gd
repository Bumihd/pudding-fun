extends "res://scripts/games/game_base.gd"
## Schmetterling jagen: Der Schmetterling folgt deiner Maus, Pudding jagt ihn und wird mit
## der Zeit schneller. Halte durch! 3 Leben, jede Sekunde ein Punkt, 60 s geschafft = Bonus.

const DURATION := 60.0
const CEILING := 190.0          # so hoch über dem Boden darf der Schmetterling höchstens fliegen
const FLY_SPEED := 360.0

var _fly: Sprite2D
var _fly_tex: Array[Texture2D]
var _vel := Vector2.ZERO
var _arena := Vector2.ZERO
var _elapsed := 0.0
var _safe := 0.0
var _point_t := 0.0


func _game_prepare() -> void:
	title = "Schmetterling jagen"
	hint = "Der Schmetterling folgt der Maus  ·  nicht schnappen lassen!"
	time_left = DURATION
	lives = 3
	var w := minf(1000.0, bounds.size.x - 60.0)
	_arena = Vector2(bounds.end.x - w - 20.0, bounds.end.x - 20.0)
	_fly_tex = frames("butterfly", 3)
	_fly = sprite(_fly_tex[0], Vector2((_arena.x + _arena.y) / 2.0, ground_y - 120.0))
	_fly.z_index = 4


func _game_idle(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "sit")
	_flutter(delta, _fly.position)


func _flutter(delta: float, target: Vector2) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	target.x = clampf(target.x, _arena.x, _arena.y)
	target.y = clampf(target.y, ground_y - CEILING, ground_y - 14.0)
	var want := (target - _fly.position)
	_vel = _vel.lerp(want.limit_length(FLY_SPEED / 0.25) * 0.25, minf(1.0, delta * 8.0))
	_vel = _vel.limit_length(FLY_SPEED)
	_fly.position += (_vel + Vector2(cos(t * 2.3) * 22.0, sin(t * 7.0) * 30.0)) * delta
	_fly.position.y = clampf(_fly.position.y, ground_y - CEILING - 8.0, ground_y - 10.0)
	_fly.texture = _fly_tex[[0, 1, 2, 1][int(t * 14.0) % 4]]
	_fly.flip_h = _vel.x < 0.0


func _game_update(delta: float) -> void:
	_elapsed += delta
	_safe -= delta
	_flutter(delta, mouse())
	_fly.modulate.a = 0.35 + 0.65 * float(int(_safe * 10.0) % 2) if _safe > 0.0 else 1.0

	var speed := lerpf(170.0, 340.0, _elapsed / DURATION)
	var b := _fly.position
	dog_move(b.x, speed, delta)
	var above := ground_y - b.y
	if not dog_air and absf(b.x - dog.position.x) < 55.0 and above > 55.0:
		dog_jump(clampf(sqrt(2.0 * GRAVITY * maxf(above - 35.0, 10.0)) + 30.0, 400.0, 820.0))
	if _safe <= 0.0 and dog_reach(b) < 16.0:
		_caught()

	_point_t += delta
	if _point_t >= 1.0:
		_point_t -= 1.0
		score += 1
	main.hud.set_info(score, time_left, lives, main.record_for("butterfly"))


func _caught() -> void:
	lives -= 1
	_safe = 1.6
	dog_special("catch", 0.4)
	stars(_fly.position, 5)
	popup("Schnapp!", _fly.position, Color8(230, 110, 150))
	_vel = Vector2(randf_range(-1, 1), -1).normalized() * FLY_SPEED
	if lives <= 0:
		finish("Pudding hat ihn erwischt.")


func _game_timeout() -> void:
	score += 10
	hearts(_fly.position, 4)
	finish("Durchgehalten! +10 Bonus")


func _game_after(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "cheer" if lives > 0 else "happy")
	_flutter(delta, _fly.position + Vector2(0, -200))
