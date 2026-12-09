class_name InputSetup
extends RefCounted
## Registers both control schemes in the InputMap at startup.
##  * Keyboard + mouse: WASD, right-drag orbit, wheel zoom, F listen.
##  * Keyboard only:    arrows, Q/E rotate, Z/X zoom, PgUp/PgDn tilt, Space listen.
## Shared: R recall egg, H controls, U hide interface, F11 fullscreen.

const BINDINGS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"cam_rotate_left": [KEY_Q],
	"cam_rotate_right": [KEY_E],
	"cam_zoom_in": [KEY_Z, KEY_EQUAL, KEY_KP_ADD],
	"cam_zoom_out": [KEY_X, KEY_MINUS, KEY_KP_SUBTRACT],
	"cam_tilt_up": [KEY_PAGEUP],
	"cam_tilt_down": [KEY_PAGEDOWN],
	"listen": [KEY_F, KEY_SPACE],
	"recall_egg": [KEY_R],
	"toggle_help": [KEY_H, KEY_F1],
	"toggle_ui": [KEY_U],
	"toggle_fullscreen": [KEY_F11],
}


static func register() -> void:
	for action in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
