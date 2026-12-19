extends Control
## Anzeige während eines Minigames (unskaliert, Fensterpixel): oben Punkte, Zeit/Leben und
## Rekord, in der Mitte der Countdown, "+3"-Popups und am Ende das Ergebnis.

signal result_closed

const BG := Color(1.0, 1.0, 0.96, 0.95)
const BORDER := Color8(74, 48, 8)
const TEXT := Color8(40, 28, 8)
const ACCENT := Color8(226, 120, 40)

var ui_scale := 1.0
var bounds_size := Vector2(1000, 800)

var _top: PanelContainer
var _title: Label
var _info: Label
var _hint: Label
var _count: Label
var _result: PanelContainer
var _result_label: Label
var _result_timer := 0.0


func _ready() -> void:
	visible = false
	z_index = 40
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var u := ui_scale

	_top = _panel()
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", int(1 * u))
	_top.add_child(col)
	_title = _label(15, true)
	_info = _label(13, false)
	_hint = _label(10.5, false)
	_hint.modulate = Color(1, 1, 1, 0.75)
	for l in [_title, _info, _hint]:
		col.add_child(l)

	_count = _label(64, true)
	_count.add_theme_color_override("font_color", ACCENT)
	_count.add_theme_color_override("font_outline_color", Color(1, 1, 0.95))
	_count.add_theme_constant_override("outline_size", int(10 * u))
	_count.visible = false
	add_child(_count)

	_result = _panel()
	_result_label = _label(20, true)
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.add_child(_result_label)
	_result.visible = false


func _panel() -> PanelContainer:
	var u := ui_scale
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = BG
	box.border_color = BORDER
	box.set_border_width_all(int(3 * u))
	box.set_corner_radius_all(int(4 * u))
	box.content_margin_left = 14 * u
	box.content_margin_right = 14 * u
	box.content_margin_top = 6 * u
	box.content_margin_bottom = 7 * u
	p.add_theme_stylebox_override("panel", box)
	add_child(p)
	return p


func _label(size: float, bold: bool) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", TEXT)
	l.add_theme_font_size_override("font_size", int(size * ui_scale))
	if bold:
		var f := SystemFont.new()
		f.font_weight = 800
		l.add_theme_font_override("font", f)
	return l


func open(title: String, hint: String) -> void:
	visible = true
	_title.text = title
	_hint.text = hint + "   ·   Esc oder Rechtsklick beendet"
	_info.text = ""
	_result.visible = false
	_top.visible = true
	_place_top()


func close() -> void:
	visible = false
	_count.visible = false
	_result.visible = false


func set_info(score: int, time_left: float, lives: int, record: int, extra := "") -> void:
	var parts: PackedStringArray = ["Punkte %d" % score]
	if time_left >= 0.0:
		parts.append("Zeit %d" % ceili(time_left))
	if lives >= 0:
		parts.append("♥".repeat(lives) + "♡".repeat(maxi(0, 3 - lives)))
	if extra != "":
		parts.append(extra)
	parts.append("Rekord %d" % record)
	_info.text = "   ".join(parts)
	_place_top()


func _place_top() -> void:
	_top.size = _top.get_combined_minimum_size()
	_top.position = Vector2((bounds_size.x - _top.size.x) / 2.0, 14 * ui_scale)


## 3, 2, 1, dann "Los!" (n = 0).
func countdown(n: int) -> void:
	_count.visible = true
	_count.text = str(n) if n > 0 else "Los!"
	_count.size = _count.get_combined_minimum_size()
	_count.pivot_offset = _count.size / 2.0
	_count.position = (bounds_size - _count.size) / 2.0 - Vector2(0, 60 * ui_scale)
	_count.scale = Vector2(1.6, 1.6)
	_count.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_count, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if n == 0:
		tw.tween_interval(0.25)
		tw.tween_property(_count, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func(): _count.visible = false)


func popup(text: String, at_px: Vector2, color: Color) -> void:
	var l := _label(15, true)
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(1, 1, 0.95))
	l.add_theme_constant_override("outline_size", int(5 * ui_scale))
	add_child(l)
	l.size = l.get_combined_minimum_size()
	l.position = at_px - Vector2(l.size.x / 2.0, l.size.y + 30 * ui_scale)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 40 * ui_scale, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)


func show_result(title: String, score: int, record: bool, text: String) -> void:
	_top.visible = false
	_count.visible = false
	var lines: PackedStringArray = [title, "", "%d Punkte" % score]
	if record:
		lines.append("★ Neuer Rekord! ★")
	if text != "":
		lines.append(text)
	_result_label.text = "\n".join(lines)
	_result.visible = true
	_result.size = _result.get_combined_minimum_size()
	_result.pivot_offset = _result.size / 2.0
	_result.position = (bounds_size - _result.size) / 2.0 - Vector2(0, 60 * ui_scale)
	_result.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_result, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_result_timer = 3.6


func result_open() -> bool:
	return _result.visible


func dismiss_result() -> void:
	if _result.visible:
		_result_timer = 0.0
		_result.visible = false
		result_closed.emit()


func _process(delta: float) -> void:
	if _result.visible and _result_timer > 0.0:
		_result_timer -= delta
		if _result_timer <= 0.0:
			dismiss_result()
