extends Node2D
## Grundlage aller Minigames. Liegt in "world" (Koordinaten in Punkten, wie der Hund).
## Ein Spiel überschreibt _game_start(), _game_update(delta), _game_click(pos, pressed) und
## ruft am Ende finish(score) auf. Der Hund steht während des Spiels im State "game" und wird
## nur über dog.game_play()/game_frame() und seine position bewegt.

signal finished(score: int, text: String)

const GRAVITY := 1500.0
static var TEX_CACHE := {}

var main: Node                 # main.gd (Maus, Sprechblase, Plattformen)
var dog: Node
var bounds := Rect2()
var ground_y := 0.0
var title := ""
var score := 0
var time_left := -1.0          # < 0: kein Zeitlimit
var lives := -1                # < 0: keine Leben
var hint := ""
var running := false
var _countdown := 0.0
var _over := false


func setup(main_node: Node) -> void:
	main = main_node
	dog = main.dog
	bounds = dog.bounds
	ground_y = dog.ground.y


func _ready() -> void:
	_countdown = 2.4
	main.hud.countdown(3)
	_game_prepare()


func _process(delta: float) -> void:
	if _over:
		_game_after(delta)
		return
	if _countdown > 0.0:
		var before := ceili(_countdown / 0.8)
		_countdown -= delta
		var now := ceili(_countdown / 0.8)
		if now != before and now > 0:
			main.hud.countdown(now)
		if _countdown <= 0.0:
			main.hud.countdown(0)
			running = true
			_game_start()
		_game_idle(delta)
		return
	if time_left > 0.0:
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			_game_timeout()
			return
	_game_update(delta)


func click(pos: Vector2, pressed: bool) -> void:
	if running and not _over:
		_game_click(pos, pressed)


func key(event: InputEventKey) -> void:
	if running and not _over:
		_game_key(event)


func finish(text: String = "") -> void:
	if _over:
		return
	_over = true
	running = false
	finished.emit(score, text)


func mouse() -> Vector2:
	return main.mouse_world()


# ---- zum Überschreiben ----------------------------------------------------------------

func _game_prepare() -> void:
	pass

func _game_idle(_delta: float) -> void:     # während des Countdowns
	pass

func _game_start() -> void:
	pass

func _game_update(_delta: float) -> void:
	pass

func _game_after(_delta: float) -> void:     # nach dem Ende (Ausklingen)
	pass

func _game_click(_pos: Vector2, _pressed: bool) -> void:
	pass

func _game_key(_event: InputEventKey) -> void:
	pass

func _game_timeout() -> void:
	finish()


# ---- Hilfen: Texturen, Sprites, Effekte ------------------------------------------------

## Spiel-Sprite aus pet/sprites/game/, 2-fach vergrößert (gleiche Pixelgröße wie Pudding).
static func tex(name: String) -> Texture2D:
	if TEX_CACHE.has(name):
		return TEX_CACHE[name]
	var path := "res://sprites/game/%s.png" % name
	if not FileAccess.file_exists(path):
		path = "res://sprites/%s.png" % name
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_warning("Sprite fehlt: %s" % name)
		return null
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	TEX_CACHE[name] = t
	return t


static func frames(base: String, count: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for i in count:
		out.append(tex("%s_%d" % [base, i]))
	return out


func sprite(texture: Texture2D, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.position = pos
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	return s


## Kurzlebiger Effekt: animiert, fliegt, verblasst, verschwindet von selbst.
func fx(textures: Array[Texture2D], pos: Vector2, life := 0.6, vel := Vector2.ZERO, grav := 0.0,
		fps := 10.0, fade := true, spin := 0.0) -> void:
	var s := sprite(textures[0], pos)
	s.z_index = 5
	_effects.append({"s": s, "tex": textures, "t": 0.0, "life": life, "v": vel, "g": grav,
		"fps": fps, "fade": fade, "spin": spin})


var _effects: Array[Dictionary] = []


func _physics_process(delta: float) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[i]
		var s: Sprite2D = e["s"]
		if not is_instance_valid(s):
			_effects.remove_at(i)
			continue
		e["t"] += delta
		e["v"].y += e["g"] * delta
		s.position += e["v"] * delta
		s.rotation += e["spin"] * delta
		var tx: Array = e["tex"]
		s.texture = tx[mini(int(e["t"] * e["fps"]), tx.size() - 1)] if e["fps"] > 0.0 else tx[0]
		if e["fade"]:
			s.modulate.a = clampf(1.0 - pow(e["t"] / e["life"], 2.0), 0.0, 1.0)
		if e["t"] >= e["life"]:
			s.queue_free()
			_effects.remove_at(i)


# ---- Hund bewegen (am Boden laufen, springen, landen) -------------------------------------

var dog_vy := 0.0
var dog_air := false
var _land_t := 0.0
var _special := ""             # Einmal-Animation (catch, dizzy …), überdeckt Laufen kurz
var _special_t := 0.0


## Läuft Richtung target_x (höchstens max_speed Punkte/s), fällt, landet. Gibt die Geschwindigkeit zurück.
func dog_move(target_x: float, max_speed: float, delta: float, idle_anim := "idle") -> float:
	var step := clampf(target_x - dog.position.x, -max_speed * delta, max_speed * delta)
	var lo := bounds.position.x + 24.0
	var hi := bounds.end.x - 24.0
	dog.position.x = clampf(dog.position.x + step, lo, hi)
	var speed := step / maxf(delta, 0.0001)
	if dog_air:
		dog_vy += GRAVITY * delta
		dog.position.y += dog_vy * delta
		if dog.position.y >= ground_y:
			dog.position.y = ground_y
			dog_air = false
			dog_vy = 0.0
			_land_t = 0.22
	_land_t -= delta
	_special_t -= delta
	_dog_animate(speed, idle_anim)
	return speed


func dog_jump(power := 640.0) -> bool:
	if dog_air:
		return false
	dog_air = true
	dog_vy = -power
	return true


## Kurze Einmal-Animation (z.B. "catch" beim Schnappen, "dizzy" bei Treffer).
func dog_special(anim: String, seconds: float) -> void:
	_special = anim
	_special_t = seconds
	dog.game_play(anim, 0.0, true)


func dog_mouth() -> Vector2:
	return dog.position + Vector2(15.0 * dog.direction, -40.0)


## Abstand eines Punkts zu Puddings Schnauze: oben am Kopf oder unten am Boden (er senkt den Kopf).
func dog_reach(p: Vector2) -> float:
	var nose_low: Vector2 = dog.position + Vector2(17.0 * dog.direction, -10.0)
	var d := p.distance_to(dog_mouth())
	# zwischen Kopf und Boden: waagrechter Abstand zur Schnauze zählt
	var top: float = dog_mouth().y
	if p.y >= top and p.y <= nose_low.y:
		d = minf(d, absf(p.x - nose_low.x))
	return minf(d, p.distance_to(nose_low))


func _dog_animate(speed: float, idle_anim: String) -> void:
	var face := signf(speed) if absf(speed) > 20.0 else 0.0
	if _special_t > 0.0:
		dog.game_play(_special, face)
	elif dog_air:
		var f := 1 if dog_vy < -320.0 else (2 if dog_vy < -90.0 else (3 if dog_vy < 120.0 else 4))
		dog.game_frame("jump", f, face)
	elif _land_t > 0.0:
		dog.game_play("land", face)
	elif absf(speed) > 25.0:
		dog.game_play("walk", face, false, clampf(absf(speed) / 70.0, 1.0, 3.2))
	else:
		dog.game_play(idle_anim, face)


func hearts(pos: Vector2, n := 3) -> void:
	for i in n:
		fx([tex("heart")], pos + Vector2(randf_range(-10, 10), -6), randf_range(0.8, 1.2),
			Vector2(randf_range(-40, 40), randf_range(-110, -70)), 60.0, 0.0)


func stars(pos: Vector2, n := 5) -> void:
	for i in n:
		var a := randf() * TAU
		fx(frames("star", 2), pos, randf_range(0.35, 0.6), Vector2(cos(a), sin(a)) * randf_range(80, 160), 200.0, 8.0)


func poof(pos: Vector2) -> void:
	fx(frames("poof", 4), pos, 0.4, Vector2(0, -10), 0.0, 10.0, true)


## "+3" usw. über einer Stelle der Welt, in der HUD-Ebene (scharfe Schrift).
func popup(text: String, pos: Vector2, color := Color8(255, 150, 60)) -> void:
	main.hud.popup(text, pos * main.ui_scale, color)


func say(key: String) -> void:
	main.game_line(key)
