extends SceneTree
## Spielt jedes Minigame ein paar Sekunden mit simulierter Maus durch und macht Bilder.
##   godot --path pet -s res://tools/test_games.gd [-- --shots <ordner>]

var m
var t := 0.0
var queue := ["treats", "ball", "hide", "butterfly", "cats"]
var cur := ""
var phase_t := 0.0
var shots := ""
var shot_n := 0
var fails := 0
var log_lines: PackedStringArray = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and i + 1 < args.size():
		shots = args[i + 1]
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)


func _process(delta: float) -> bool:
	t += delta
	if t < 1.0:
		return false
	if cur == "":
		if queue.is_empty():
			print("ERGEBNIS: ", "ALLES OK" if fails == 0 else "%d FEHLER" % fails)
			return true
		cur = queue.pop_front()
		phase_t = 0.0
		m.dog.position = Vector2(m.dog.home_range.x, m.dog.ground.y)
		m.start_game(cur)
		_check(m.game != null and m.dog.state == "game", cur + ": Spiel läuft, Hund im Spielmodus")
		return false
	phase_t += delta
	var g = m.game
	var w: float = m.dog.bounds.size.x
	# simulierte Maus: wandert hin und her im rechten Bereich
	m.mouse_override = Vector2(w - 300.0 + sin(phase_t * 1.3) * 250.0, m.dog.ground.y - 120.0 + sin(phase_t * 2.1) * 60.0)
	if g != null and g.running:
		match cur:
			"treats":
				var low := -INF
				for it in g._items:
					if not it["landed"] and it["kind"] != "sock" and it["s"].position.y > low:
						low = it["s"].position.y
						m.mouse_override.x = it["s"].position.x
			"ball":
				if g._phase == "ready":
					m.mouse_override = g._ball.position
					g.click(g._ball.position, true)
					g._drag_vel = Vector2(-700, -650)
					g.click(g._ball.position, false)
			"hide":
				if g._phase == "hidden" and g._t > 1.0:
					g.click(g._tail.position, true)
			"cats":
				g._shoot()
	if shots != "" and (absf(phase_t - 3.4) < delta * 0.6 or absf(phase_t - 6.2) < delta * 0.6):
		_shot()
	if phase_t > 7.5 and g != null and not g._over:
		log_lines.append("%s: Punkte nach 5 s Spiel = %d" % [cur, g.score])
		_check(cur == "butterfly" or g.score > 0, cur + ": Punkte gesammelt (%d)" % g.score)
		g.finish("Test")
	if phase_t > 8.3 and m.hud.result_open() and shots != "" and absf(phase_t - 8.4) < delta * 0.6:
		_shot()
	if phase_t > 9.0:
		m.hud.dismiss_result()
		_check(m.game == null and m.dog.state != "game", cur + ": sauber beendet, Hund wieder frei")
		_check(m.dog.visible, cur + ": Hund sichtbar")
		cur = ""
		t = 0.5
	return false


func _shot() -> void:
	shot_n += 1
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%d.png" % [shots, cur, shot_n])


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FEHLER ") + what)
	if not ok:
		fails += 1


func _finalize() -> void:
	for l in log_lines:
		print(l)
