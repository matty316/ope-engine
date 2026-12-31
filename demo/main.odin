package demo

import "../ope"

main :: proc() {
	ope.init()

	texture := ope.load_texture("../textures/container.jpg")
	shape := ope.init_quad()

	for !ope.window_should_close() {
		ope.begin_drawing()

		ope.draw_shape(&shape, &texture)
		ope.draw_floor(&texture)

		ope.end_drawing()
	}

	ope.destroy_texture(&texture)
	ope.destroy_shape(&shape)
	ope.cleanup()
}
