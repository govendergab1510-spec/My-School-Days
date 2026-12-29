class_name Thumbstick
extends Control
## Responsive multi-touch virtual thumbstick (bottom-left) for Android landscape brawling.
## Named Thumbstick to avoid hiding Godot 4.8's native VirtualJoystick class.

const OUTER_R := 118.0
const KNOB_R := 52.0
const DEADZONE := 0.12

var output: Vector2 = Vector2.ZERO
var _touch_idx: int = -1
var _mouse_down: bool = false
var _knob: Vector2 = Vector2.ZERO


func _init() -> void:
	custom_minimum_size = Vector2(280, 280)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var c: Vector2 = size * 0.5
	draw_circle(c, OUTER_R + 7.0, Color(0.12, 0.09, 0.19, 0.36))
	draw_circle(c, OUTER_R, Color(1.0, 0.96, 0.94, 0.30))
	draw_arc(c, OUTER_R, 0.0, TAU, 56, Color(0.12, 0.09, 0.19, 0.85), 5.0, true)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_circle(c + d * (OUTER_R * 0.72), 6.0, Color(1.0, 0.98, 0.94, 0.72))

	var kp: Vector2 = c + _knob
	draw_circle(kp + Vector2(0, 6), KNOB_R, Color(0.12, 0.09, 0.19, 0.30))
	draw_circle(kp, KNOB_R, Color(1.0, 0.38, 0.56, 0.92))
	draw_arc(kp, KNOB_R, 0.0, TAU, 40, Color(0.12, 0.09, 0.19, 0.95), 5.0, true)
	draw_circle(kp + Vector2(-13, -15), 11.0, Color(1.0, 1.0, 1.0, 0.55))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var te := ev as InputEventScreenTouch
		if te.pressed and _touch_idx == -1:
			_touch_idx = te.index
			_move_knob(te.position)
			accept_event()
		elif not te.pressed and te.index == _touch_idx:
			_release()
			accept_event()
	elif ev is InputEventScreenDrag:
		var de := ev as InputEventScreenDrag
		if de.index == _touch_idx:
			_move_knob(de.position)
			accept_event()
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_down = true
				_move_knob(mb.position)
				accept_event()
			elif _mouse_down:
				_release()
				accept_event()
	elif ev is InputEventMouseMotion and _mouse_down:
		_move_knob((ev as InputEventMouseMotion).position)
		accept_event()


func _move_knob(pos: Vector2) -> void:
	var c: Vector2 = size * 0.5
	var d: Vector2 = pos - c
	if d.length() > OUTER_R:
		d = d.normalized() * OUTER_R
	_knob = d
	var raw: Vector2 = d / OUTER_R
	output = Vector2.ZERO if raw.length() < DEADZONE else raw
	queue_redraw()


func _release() -> void:
	_touch_idx = -1
	_mouse_down = false
	_knob = Vector2.ZERO
	output = Vector2.ZERO
	queue_redraw()
