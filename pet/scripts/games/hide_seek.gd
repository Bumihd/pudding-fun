extends "res://scripts/games/game_base.gd"
## Verstecken: Pudding versteckt sich hinter einem deiner Fenster (oder am Bildschirmrand),
## nur die Schwanzspitze wedelt hervor. Finden und anklicken! Je schneller, desto mehr Punkte.
## 5 Runden. Nach ein paar Sekunden wedelt er auffälliger, nach 15 s gibt er auf und kichert.

const ROUNDS := 5
const GIVE_UP := 15.0

var _round := 0
var _tail: Sprite2D
var _tail_tex: Array[Texture2D]
var _spot := {}
var _t := 0.0
var _phase := "hide"            # hide (unsichtbar, sucht Versteck) | hidden | found
var _wait := 0.0


func _game_prepare() -> void:
	title = "Verstecken"
	hint = "Finde Puddings Schwanzspitze und klick drauf"
	_tail_tex = frames("tail", 3)
	_tail = sprite(_tail_tex[1], Vector2.ZERO)
	_tail.visible = false
	_tail.z_index = 4


func _game_idle(delta: float) -> void:
	dog_move(dog.position.x, 0.0, delta, "sit")


func _game_start() -> void:
	_next_round()


func _next_round() -> void:
	_round += 1
	if _round > ROUNDS:
		finish()
		return
	_phase = "hide"
	_wait = 0.6
	poof(dog.position + Vector2(0, -20))
	dog.visible = false
	main.bubble.visible = false     # Sprechblase verrät sonst das Versteck


func _hide_somewhere() -> void:
	var spots: Array[Dictionary] = []
	for p in dog.platforms:
		var w: float = p["x2"] - p["x1"]
		if w > 60.0 and p["y"] > bounds.position.y + 40.0:
			spots.append({"pos": Vector2(randf_range(p["x1"] + 20.0, p["x2"] - 20.0), p["y"]), "rot": 0.0})
	# Bildschirmränder gehen immer
	var top := bounds.position.y + 80.0
	spots.append({"pos": Vector2(bounds.position.x, randf_range(top, ground_y - 60.0)), "rot": PI / 2.0})
	spots.append({"pos": Vector2(bounds.end.x, randf_range(top, ground_y - 60.0)), "rot": -PI / 2.0})
	_spot = spots[randi() % spots.size()]
	_tail.rotation = _spot["rot"]
	# Spitze schaut 14 Punkte über die Kante hinaus
	_tail.position = _spot["pos"] + Vector2(0, -10).rotated(_spot["rot"])
	_tail.visible = true
	_tail.modulate.a = 1.0
	_phase = "hidden"
	_t = 0.0


func _game_update(delta: float) -> void:
	_t += delta
	match _phase:
		"hide":
			_wait -= delta
			if _wait <= 0.0:
				_hide_somewhere()
		"hidden":
			var fast := _t > 6.0
			var fps := 9.0 if fast else 4.0
			var f := int(_t * fps) % 4
			_tail.texture = _tail_tex[[0, 1, 2, 1][f]]
			_tail.scale = Vector2.ONE * (1.0 + (0.12 * absf(sin(_t * 6.0)) if fast else 0.0))
			if fast and int(_t * 2.0) != int((_t - delta) * 2.0):
				fx(frames("star", 2), _tail.position + Vector2(randf_range(-8, 8), -14).rotated(_tail.rotation), 0.5,
					Vector2(randf_range(-20, 20), -40).rotated(_tail.rotation), 0.0, 6.0)
			if _t > GIVE_UP:
				_reveal(0)
		"found":
			_wait -= delta
			dog_move(dog.position.x, 0.0, delta, "cheer")
			if _wait <= 0.0:
				_next_round()
	main.hud.set_info(score, -1.0, -1, main.record_for("hide"), "Runde %d/%d" % [mini(_round, ROUNDS), ROUNDS])


func _game_click(pos: Vector2, pressed: bool) -> void:
	if not pressed or _phase != "hidden":
		return
	if pos.distance_to(_tail.position) < 26.0:
		var pts := maxi(1, 10 - int(_t))
		score += pts
		popup("+%d  Gefunden!" % pts, _tail.position)
		_reveal(pts)
	else:
		popup("Nö!", pos, Color8(150, 130, 110))


func _reveal(pts: int) -> void:
	_phase = "found"
	_wait = 1.5
	_tail.visible = false
	# Pudding hüpft am Versteck hervor (am Boden, unter dem Versteck)
	var x := clampf(_spot["pos"].x, bounds.position.x + 30.0, bounds.end.x - 30.0)
	var on_platform: bool = _spot["rot"] == 0.0 and _spot["pos"].y < ground_y - 20.0
	dog.position = Vector2(x, _spot["pos"].y if on_platform else ground_y)
	if on_platform:
		ground_y = _spot["pos"].y
	else:
		ground_y = dog.ground.y
	dog.visible = true
	dog_air = false
	dog_jump(420.0)
	if pts > 0:
		hearts(dog.position + Vector2(0, -40), 3)
	else:
		popup("Hihi, hier bin ich!", dog.position + Vector2(0, -20), Color8(150, 130, 110))


func _game_after(delta: float) -> void:
	dog.visible = true
	dog_move(dog.position.x, 0.0, delta, "cheer")
