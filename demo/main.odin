package demo

import "core:math/linalg"

import "../ope"

LOOK_SENSITIVITY :: 1000

main :: proc() {
	ope.init(.Metal)
	defer ope.cleanup()

	texture := ope.load_texture("../textures/container.jpg")
	defer ope.destroy_texture(&texture)

	v, i := generate_sphere()
	shape := ope.init_shape(v[:], i[:])
	defer ope.destroy_shape(&shape)

	for !ope.window_should_close() {
		update()

		ope.begin_drawing()
		defer ope.end_drawing()

		ope.draw_shape(&shape, color = {1, 0, 0, 1})
	}
}

update :: proc() {
	mouse_rel := ope.mouse_move()
	ope.process_look(mouse_rel.x, mouse_rel.y)

	keys := ope.get_keys()
	movement: ope.Movement
	if keys[ope.Key.W] do movement += {.Forward}
	if keys[ope.Key.S] do movement += {.Backward}
	if keys[ope.Key.A] do movement += {.Left}
	if keys[ope.Key.D] do movement += {.Right}

	if ope.get_gamepad_button(.DPAD_UP) do movement += {.Forward}
	if ope.get_gamepad_button(.DPAD_DOWN) do movement += {.Backward}
	if ope.get_gamepad_button(.DPAD_LEFT) do movement += {.Left}
	if ope.get_gamepad_button(.DPAD_RIGHT) do movement += {.Right}

	DEADZONE :: 0.15
	lx := ope.get_gamepad_axis(.LEFTX)
	ly := ope.get_gamepad_axis(.LEFTY)
	if ly < -DEADZONE do movement += {.Forward}
	if ly > DEADZONE do movement += {.Backward}
	if lx < -DEADZONE do movement += {.Left}
	if lx > DEADZONE do movement += {.Right}

	rx := ope.get_gamepad_axis(.RIGHTX)
	ry := ope.get_gamepad_axis(.RIGHTY)

	mag := linalg.length([2]f32{rx, ry})
	if mag > DEADZONE {
		scale := (mag - DEADZONE) / (1.0 - DEADZONE) / mag
		rx *= scale
		ry *= scale

		xoffset := rx * LOOK_SENSITIVITY * ope.delta_time()
		yoffset := ry * LOOK_SENSITIVITY * ope.delta_time()
		ope.process_look(xoffset, yoffset)
	}

	ope.process_movement(movement)
}
