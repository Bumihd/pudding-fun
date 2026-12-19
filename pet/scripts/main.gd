extends Node2D
## Pudding Fun: ein echtes Desktop-Haustier mit Minigames. Keine Kamera, kein Mikrofon, kein
## LLM, kein Netzwerk. Fensterkanten und Pausen kommen vom kleinen Swift-Helper
## (helper/pudding-desktop), der als Kindprozess läuft und JSON-Zeilen schreibt.
##
## Maus: Klick streicheln, halten/ziehen hochheben, Doppelklick Spiele-Menü, Rechtsklick Menü.

const DogScript := preload("res://scripts/dog.gd")
const BubbleScript := preload("res://scripts/speech_bubble.gd")
const LineServiceScript := preload("res://scripts/lines/line_service.gd")
const JsonLineProvider := preload("res://scripts/lines/json_line_provider.gd")
const EventStats := preload("res://scripts/lines/event_stats.gd")
const SoundScript := preload("res://scripts/sound_player.gd")
const TrailScript := preload("res://scripts/rainbow_trail.gd")
const MenuScript := preload("res://scripts/pet_menu.gd")
const FeedScript := preload("res://scripts/desktop_feed.gd")
const HudScript := preload("res://scripts/games/game_hud.gd")

const GAMES := {
	"treats":    {"script": "res://scripts/games/treat_rain.gd",      "name": "Leckerli-Regen",       "icon": "res://sprites/game/cookie.png"},
	"ball":      {"script": "res://scripts/games/ball_throw.gd",      "name": "Ball werfen",          "icon": "res://sprites/item_ball.png"},
	"hide":      {"script": "res://scripts/games/hide_seek.gd",       "name": "Verstecken",           "icon": "res://sprites/game/tail_1.png"},
	"butterfly": {"script": "res://scripts/games/butterfly_chase.gd", "name": "Schmetterling jagen",  "icon": "res://sprites/game/butterfly_0.png"},
	"cats":      {"script": "res://scripts/games/cat_invasion.gd",    "name": "Katzen-Alarm im All",  "icon": "res://sprites/game/cat_orange_0.png"},
}
const DRAG_START := 5.0               # Punkte Mausweg, ab dem aus Klick Hochheben wird
const HOLD_START := 0.3               # oder so lange gedrückt halten
const CONFIG_PATH := "res://../config.json"
const HELPER_PATH := "res://../helper/pudding-desktop"
const SCORES_PATH := "user://highscores.json"
const ALWAYS_SPEAK := ["system:bye", "system:sound_on", "system:sound_off", "game:start", "game:record", "game:end"]
const CHATTER_MIN := 150.0
const CHATTER_MAX := 330.0
const DOUBLE_CLICK := 0.32

var ui_scale := 1.0
var world: Node2D
var dog
var bubble
var lines
var feed
var sound
var trail
var menu
var games_menu
var hud
var reactions: Dictionary = {}
var stats = EventStats.new()
var config: Dictionary = {}
var game: Node2D = null               # laufendes Minigame
var game_id := ""

var _line_request := 0
var _last_hit := Rect2()
var _chatter_timer := 0.0
var _quitting := false
var _origin_pt := Vector2.ZERO        # linke obere Fensterecke in macOS-Punkten (Hauptbildschirm)
var _pressing := false
var _press_pos := Vector2.ZERO
var _press_time := 0.0
var _grab_offset := Vector2.ZERO
var _hold_velocity := Vector2.ZERO
var _speech_interval := 180.0
var _last_speech := -1.0e9
var _pending_click := 0.0
var _front_app := ""
var _bone: Sprite2D
var _bone_state := ""                 # "" | "drag" | "ground"
var _bone_armed := 0.0
var _daypart_timer := 0.0
var _rainbow_timer := 0.0
var _scores: Dictionary = {}


func _ready() -> void:
	var area := _setup_window()
	reactions = _load_json("res://data/reactions.json")
	config = _load_json(ProjectSettings.globalize_path(CONFIG_PATH).simplify_path())
	_speech_interval = float(config.get("speech", {}).get("min_interval_s", 180.0))
	_scores = _load_json(SCORES_PATH) if FileAccess.file_exists(SCORES_PATH) else {}

	world = Node2D.new()
	world.scale = Vector2(ui_scale, ui_scale)
	add_child(world)

	dog = DogScript.new()
	world.add_child(dog)
	var home: Dictionary = config.get("home", {})
	var w: float = area["bounds"].size.x
	var home_x := Vector2(w * float(home.get("from", 0.88)), w * float(home.get("to", 1.0)) - 40.0)
	dog.setup(area["bounds"], area["ground_y"], home_x)
	dog.fell_asleep.connect(func(): _handle("pet:sleep"))
	dog.falling.connect(func(_cause): _handle("pet:fell"))
	dog.landed.connect(func(cause, _impact):
		if cause == "drop":
			_handle("pet:drop"))
	dog.praise_window = float(config.get("tricks", {}).get("praise_window_s", 5.0))
	dog.trick_done.connect(func(): _handle("trick:roll"))
	dog.praise_missed.connect(func(): _handle("trick:ignored"))
	dog.reached_food.connect(_on_food_reached)
	dog.ball_delivered.connect(func(): _handle("pause:ball"))
	dog.daily.connect(func(kind): _handle("idle:" + ("night" if kind == "yawn" and dog.daypart == "night" else kind)))

	trail = TrailScript.new()
	world.add_child(trail)
	world.move_child(trail, 0)
	_bone = Sprite2D.new()
	_bone.texture = _load_texture("res://sprites/item_bone.png", 2)
	_bone.visible = false
	world.add_child(_bone)

	sound = SoundScript.new()
	sound.volume = float(config.get("sound", {}).get("volume", 0.2))
	sound.enabled = bool(config.get("sound", {}).get("enabled", true))
	add_child(sound)
	_reset_rainbow()

	bubble = BubbleScript.new()
	bubble.ui_scale = ui_scale
	bubble.bounds_width = area["bounds"].size.x * ui_scale
	add_child(bubble)

	hud = HudScript.new()
	hud.ui_scale = ui_scale
	hud.bounds_size = area["bounds"].size * ui_scale
	add_child(hud)
	hud.result_closed.connect(_close_game)

	var game_entries: Array = []
	for id in GAMES:
		game_entries.append(["game:" + id, GAMES[id]["name"], GAMES[id]["icon"]])

	menu = MenuScript.new()
	menu.ui_scale = ui_scale
	menu.bounds_size = area["bounds"].size * ui_scale
	menu.entries = game_entries + [["-"], ["come", "Komm her"], ["roll", "Rolle"], ["sit", "Sitz"],
		["fly", "Regenbogen"], ["sleep", "Schlafen"], ["-"], ["mute", "Stumm"], ["quit", "Beenden"]]
	add_child(menu)
	menu.picked.connect(_on_menu)
	menu.bone_grabbed.connect(_grab_bone)

	games_menu = MenuScript.new()        # Doppelklick: nur die Spiele
	games_menu.ui_scale = ui_scale
	games_menu.bounds_size = area["bounds"].size * ui_scale
	games_menu.entries = game_entries
	add_child(games_menu)
	games_menu.picked.connect(_on_menu)
	games_menu.bone_grabbed.connect(_grab_bone)

	lines = LineServiceScript.new()
	add_child(lines)
	lines.add_provider(JsonLineProvider.new("res://data/lines.json"))

	feed = FeedScript.new()
	add_child(feed)
	feed.message.connect(_on_desktop)
	var b: Dictionary = config.get("break", {})
	var helper := ProjectSettings.globalize_path(HELPER_PATH).simplify_path()
	if FileAccess.file_exists(helper):
		feed.start(helper, [
			"--break-after", str(float(b.get("after_min", 90)) if bool(b.get("enabled", true)) else 0.0),
			"--pause", str(b.get("pause_min", 5)), "--repeat", str(b.get("repeat_min", 30)),
		])
	else:
		print("[pet] Desktop-Helper fehlt (", helper, "), Pudding bleibt am Boden. ./start.sh baut ihn.")

	_reset_chatter()


## Ein durchsichtiges Fenster über den ganzen Hauptbildschirm (unter der Menüleiste bis ganz
## unten). Klicks gehen überall durch, außer auf dem Hund.
func _setup_window() -> Dictionary:
	var win := get_window()
	var screen := DisplayServer.get_primary_screen()
	ui_scale = maxf(1.0, DisplayServer.screen_get_scale(screen))
	var full := Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen))
	var usable := DisplayServer.screen_get_usable_rect(screen)

	win.borderless = true
	win.transparent = true
	win.always_on_top = true
	win.unresizable = true
	get_viewport().transparent_bg = true
	win.size = Vector2i(full.size.x, full.end.y - usable.position.y)
	win.position = Vector2i(full.position.x, usable.position.y)
	Engine.max_fps = 30

	_origin_pt = Vector2(win.position - full.position) / ui_scale
	var size_pt := Vector2(win.size) / ui_scale
	var ground_y := float(usable.end.y - win.position.y) / ui_scale - 2.0
	return {"bounds": Rect2(Vector2.ZERO, size_pt), "ground_y": ground_y}


func _process(delta: float) -> void:
	bubble.follow(dog.get_bubble_anchor() * ui_scale)
	if _pending_click > 0.0:
		_pending_click -= delta
		if _pending_click <= 0.0:
			_on_single_click()
	_update_drag(delta)
	_update_bone(delta)
	_update_click_region()
	_update_daypart(delta)

	if dog.state == "fly":
		trail.add_point(dog.position + Vector2(18.0 * -dog.direction, 0.0))
	else:
		trail.fade_out(delta)
	if game != null:
		return
	_rainbow_timer -= delta
	if _rainbow_timer <= 0.0:
		_reset_rainbow()
		if bool(config.get("rainbow", {}).get("enabled", true)) and dog.state != "sleep" and dog.fly_across():
			_handle("rainbow:fly")

	_chatter_timer -= delta
	if _chatter_timer <= 0.0:
		_reset_chatter()
		if dog.state in ["idle", "walk", "dangle"]:
			_handle("idle:chatter")


## Klicks gehen durchs Fenster, außer auf dem Hund. Im Spiel, im Menü, beim Tragen und beim
## Knochen nimmt das Fenster alle Klicks an.
func _update_click_region() -> void:
	var full: bool = game != null or dog.state == "held" or menu.is_open() or games_menu.is_open() \
		or _bone_state == "drag"
	var hit: Rect2 = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size / ui_scale) \
		if full else dog.get_hit_rect()
	if hit.is_equal_approx(_last_hit):
		return
	_last_hit = hit
	var r := Rect2(hit.position * ui_scale, hit.size * ui_scale)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([
		r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y),
	]))


func _unhandled_input(event: InputEvent) -> void:
	if game != null:
		_game_input(event)
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	var on_dog: bool = dog.get_hit_rect().grow(4.0).has_point(mb.position / ui_scale)
	if _bone_state == "drag":
		if mb.button_index == MOUSE_BUTTON_LEFT and _bone_armed <= 0.0:
			_drop_bone()
		get_viewport().set_input_as_handled()
		return
	for m in [menu, games_menu]:
		if m.is_open():
			if mb.pressed and not m.contains_point(mb.position):
				m.close()
				_restore_focus()
				get_viewport().set_input_as_handled()
			return
	if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		_release()
		return
	if not mb.pressed or not on_dog:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and (_pending_click > 0.0 or mb.double_click):
		_pending_click = 0.0
		_pressing = false
		_open_menu(games_menu)
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_pressing = true
		_press_pos = mouse_world()
		_press_time = 0.0
		_grab_offset = dog.position - _press_pos
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		menu.set_label("mute", "Ton an" if not sound.enabled else "Stumm")
		_open_menu(menu)


func _open_menu(m) -> void:
	m.open_at(dog.get_bubble_anchor() * ui_scale)
	DisplayServer.window_move_to_foreground()


## Gedrückt halten oder ziehen hebt den Hund hoch, kurzes Klicken streichelt.
func _update_drag(delta: float) -> void:
	if not _pressing:
		return
	_press_time += delta
	var mouse := mouse_world()
	var down := (DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT) != 0
	if dog.state != "held":
		if not down:
			_release()
		elif mouse.distance_to(_press_pos) > DRAG_START or _press_time > HOLD_START:
			_hold_velocity = Vector2.ZERO
			dog.pick_up()
			_handle("pet:pickup")
		return
	var target := mouse + _grab_offset
	if delta > 0.0:
		_hold_velocity = _hold_velocity.lerp((target - dog.position) / delta, 0.4)
	dog.hold_at(target)
	if not down:
		_release()


func _release() -> void:
	if not _pressing:
		return
	_pressing = false
	if dog.state == "held":
		dog.drop(_hold_velocity)
		_restore_focus()
	elif not dog.is_busy():
		_pending_click = DOUBLE_CLICK


func _on_single_click() -> void:
	var cd := float(config.get("sound", {}).get("click_sound_cooldown_s", 8.0))
	if dog.praise():
		sound.play("yip")
		_handle("trick:praised")
	elif dog.state == "ball":
		sound.play("yip", cd)
		dog.react("happy", 1.5)
		_handle("pause:thanks")
	elif not dog.is_busy():
		sound.play("yip", cd)
		_handle("pet:wake" if dog.state == "sleep" else "pet:click")
	_restore_focus()


# ---- Menü --------------------------------------------------------------------------------

func _on_menu(id: String) -> void:
	if id.begins_with("game:"):
		start_game(id.substr(5))
		return
	if id in ["roll", "sit", "come", "fly"]:
		dog.wake_up()
	match id:
		"come":
			_command("come")
		"roll":
			_command("roll")
		"fly":
			_command("fly")
		"sit":
			dog.react("sit", 6.0)
			_handle("voice:sit")
		"sleep":
			dog.nap()
			_handle("pet:sleep")
		"mute":
			sound.enabled = not sound.enabled
			_handle("system:sound_on" if sound.enabled else "system:sound_off")
		"quit":
			_quit()
			return
	_restore_focus()


## Ist der Hund gerade mitten im Sprung, wird es bis zu 3 s lang erneut versucht.
func _command(what: String, tries: int = 12) -> void:
	var ok := false
	match what:
		"roll": ok = dog.roll()
		"fly": ok = dog.fly_across()
		"come":
			ok = not dog.is_busy()
			if ok:
				dog.come_here()
				sound.play("woof_woof")
				_handle("action:come_here")
	if ok:
		if what == "fly":
			_handle("rainbow:fly")
	elif tries > 0:
		get_tree().create_timer(0.25).timeout.connect(func(): _command(what, tries - 1))


# ---- Minigames ---------------------------------------------------------------------------

func start_game(id: String) -> void:
	if game != null or not GAMES.has(id):
		return
	menu.close()
	games_menu.close()
	bubble.visible = false
	if _bone_state != "":
		_bone.visible = false
		_bone_state = ""
	dog.wake_up()
	dog.game_begin()
	game_id = id
	game = load(GAMES[id]["script"]).new()
	game.setup(self)
	world.add_child(game)
	game.finished.connect(_on_game_finished)
	hud.open(game.title, game.hint)
	hud.set_info(0, game.time_left, game.lives, record_for(id))
	DisplayServer.window_move_to_foreground()
	get_window().grab_focus()
	_handle("game:start")


func record_for(id: String) -> int:
	return int(_scores.get(id, 0))


func _on_game_finished(score: int, text: String) -> void:
	var record := score > record_for(game_id) and score > 0
	if record:
		_scores[game_id] = score
		var f := FileAccess.open(SCORES_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_scores))
	hud.show_result(GAMES[game_id]["name"], score, record, text)
	_handle("game:record" if record else "game:end")


func _close_game() -> void:
	if game == null:
		return
	game.queue_free()
	game = null
	game_id = ""
	hud.close()
	dog.visible = true
	dog.game_end()
	_restore_focus()


func _game_input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	var key := event as InputEventKey
	if key != null:
		if key.pressed and key.keycode == KEY_ESCAPE:
			_abort_game()
		elif game.has_method("key"):
			game.key(key)
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if hud.result_open():
		if mb.pressed:
			hud.dismiss_result()
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		_abort_game()
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		game.click(mb.position / ui_scale, mb.pressed)


func _abort_game() -> void:
	if game == null:
		return
	if hud.result_open():
		hud.dismiss_result()
		return
	game.finish("Abgebrochen.")


## Spiel-Sprüche (Start, Ende, Rekord) über die normale Spruch-Logik.
func game_line(key: String) -> void:
	_handle(key)


# ---- Füttern, Tagesrhythmus, Regenbogen ---------------------------------------------------

func _grab_bone() -> void:
	menu.close()
	games_menu.close()
	_bone_state = "drag"
	_bone_armed = 0.25
	_bone.visible = true
	_bone.position = mouse_world()


func _update_bone(delta: float) -> void:
	if _bone_state != "drag":
		return
	_bone_armed -= delta
	_bone.position = mouse_world()
	_bone.rotation = sin(Time.get_ticks_msec() / 150.0) * 0.15
	var down := (DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT) != 0
	if not down and _bone_armed <= 0.0 and _bone.get_meta("dragged", false):
		_drop_bone()
	elif down and _bone_armed <= 0.0:
		_bone.set_meta("dragged", true)


func _drop_bone() -> void:
	_bone_state = "ground"
	_bone.rotation = 0.0
	_bone.set_meta("dragged", false)
	if dog.get_hit_rect().grow(18.0).has_point(_bone.position):
		_bone.visible = false
		_bone_state = ""
		dog.feed_at(dog.position.x)
	else:
		var floor_y: float = dog.ground.y - 5.0
		var tw := create_tween()
		tw.tween_property(_bone, "position:y", floor_y, clampf((floor_y - _bone.position.y) / 900.0, 0.1, 0.8)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dog.feed_at(_bone.position.x)
	_restore_focus()


func _on_food_reached() -> void:
	_bone.visible = false
	_bone_state = ""
	_handle("food:eat")


func _update_daypart(delta: float) -> void:
	_daypart_timer -= delta
	if _daypart_timer > 0.0:
		return
	_daypart_timer = 30.0
	var d: Dictionary = config.get("daily", {})
	if not bool(d.get("enabled", true)):
		dog.daypart = "day"
		return
	var now := Time.get_datetime_dict_from_system()
	var h := float(now.hour) + float(now.minute) / 60.0
	var morning: Array = d.get("morning", [6, 10])
	var lunch: Array = d.get("lunch", [11.5, 13.5])
	var night := float(d.get("night_from", 22))
	if h >= night or h < float(morning[0]):
		dog.daypart = "night"
	elif h < float(morning[1]):
		dog.daypart = "morning"
	elif h >= float(lunch[0]) and h < float(lunch[1]):
		dog.daypart = "lunch"
	else:
		dog.daypart = "day"


func _reset_rainbow() -> void:
	var r: Array = config.get("rainbow", {}).get("every_min", [25, 60])
	_rainbow_timer = randf_range(float(r[0]), float(r[1])) * 60.0


func _load_texture(path: String, px: int) -> Texture2D:
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	img.resize(img.get_width() * px, img.get_height() * px, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


## Der Hund ist ein Overlay: nach Klick oder Spiel bekommt die vorherige App den Fokus zurück.
func _restore_focus() -> void:
	if _front_app != "" and DisplayServer.window_is_focused():
		OS.create_process("open", ["-b", _front_app])


var mouse_override := Vector2.INF     # nur für Tests (pet/tools/test_games.gd)


func left_down() -> bool:
	if mouse_override != Vector2.INF:
		return false
	return (DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT) != 0


func mouse_world() -> Vector2:
	if mouse_override != Vector2.INF:
		return mouse_override
	return (Vector2(DisplayServer.mouse_get_position()) - Vector2(get_window().position)) / ui_scale


## Nachrichten vom Swift-Helper: Fensterkanten (macOS-Punkte), vorderste App, Pausen.
func _on_desktop(msg: Dictionary) -> void:
	match str(msg.get("type", "")):
		"front":
			_front_app = str(msg.get("bundle", ""))
		"break_reminder":
			if game == null:
				dog.bring_ball(clampf(mouse_world().x, dog.home_range.x - 400.0, dog.home_range.y))
		"desktop":
			var list: Array = []
			for p in msg.get("platforms", []):
				list.append({
					"id": p["id"], "y": float(p["y"]) - _origin_pt.y,
					"x1": float(p["x1"]) - _origin_pt.x, "x2": float(p["x2"]) - _origin_pt.x,
					"wx": float(p["wx"]) - _origin_pt.x, "ww": float(p["ww"]),
				})
			dog.set_platforms(list)


# ---- Sprüche -----------------------------------------------------------------------------

func _handle(key: String, _extra: Dictionary = {}) -> void:
	var reaction: Dictionary = reactions.get(key, {})
	if reaction.has("state") and game == null:
		dog.react(str(reaction["state"]), float(reaction.get("duration", 4.0)))
	var now := Time.get_ticks_msec() / 1000.0
	if not (key in ALWAYS_SPEAK) and now - _last_speech < _speech_interval:
		return
	if game != null and not key.begins_with("game:"):
		return
	_last_speech = now
	_line_request += 1
	var request_id := _line_request
	var dt := Time.get_datetime_dict_from_system()
	var text: String = await lines.get_line(key, {"event": key, "state": dog.state, "hour": dt.hour,
		"count_today": stats.count(key)})
	if request_id != _line_request or text.is_empty() or _quitting:
		return
	bubble.say(text)


func _reset_chatter() -> void:
	_chatter_timer = randf_range(CHATTER_MIN, CHATTER_MAX)


func _quit() -> void:
	if _quitting:
		return
	var text: String = await lines.get_line("system:bye", {"event": "system:bye"})
	_quitting = true
	bubble.say(text if not text.is_empty() else "Tschüss!", 1.5)
	dog.react("happy", 2.0)
	await get_tree().create_timer(1.3).timeout
	feed.stop()
	get_tree().quit()


func _load_json(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("JSON konnte nicht geladen werden: %s" % path)
	return {}
