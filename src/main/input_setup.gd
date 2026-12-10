class_name InputSetup
extends RefCounted
## Registers both control schemes in the InputMap at startup.
##  * Keyboard + mouse: WASD move, right-drag orbit, wheel zoom.
##  * Keyboard only:    arrows move, , and . rotate, Z/X zoom, PgUp/PgDn tilt.
## Shared: E/Enter interact, Q/Right Shift drop or throw, F/Space pet or
## listen, 1/2/3 commands (come, stay, bed), R recall egg, H controls,
## U hide interface, Esc menu, F11 fullscreen, F3 dev panel (dev builds).

const BINDINGS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"cam_rotate_left": [KEY_COMMA],
	"cam_rotate_right": [KEY_PERIOD],
	"cam_zoom_in": [KEY_Z, KEY_EQUAL, KEY_KP_ADD],
	"cam_zoom_out": [KEY_X, KEY_MINUS, KEY_KP_SUBTRACT],
	"cam_tilt_up": [KEY_PAGEUP],
	"cam_tilt_down": [KEY_PAGEDOWN],
	"interact": [KEY_E, KEY_ENTER, KEY_KP_ENTER],
	"drop": [KEY_Q, KEY_SHIFT],
	"listen": [KEY_F, KEY_SPACE],
	"cmd_come": [KEY_1, KEY_KP_1],
	"cmd_stay": [KEY_2, KEY_KP_2],
	"cmd_bed": [KEY_3, KEY_KP_3],
	"recall_egg": [KEY_R],
	"toggle_help": [KEY_H, KEY_F1],
	"toggle_ui": [KEY_U],
	"toggle_fullscreen": [KEY_F11],
	"menu": [KEY_ESCAPE],
	"dev_panel": [KEY_F3],
	"speed_down": [KEY_F5],
	"speed_up": [KEY_F6],
	# Milestone 004: expeditions
	"expo_bag": [KEY_B],
	"expo_map": [KEY_M],
	"expo_home": [KEY_G],
}


static func register() -> void:
	for action in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
