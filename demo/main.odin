package demo

import "../ope"

main :: proc() {
	ope.init()

	texture := ope.load_texture("../textures/container.jpg")
	shape := ope.init_quad(&texture)

	for !ope.window_should_close() {
		ope.begin_drawing()

		ope.draw_shape(&shape)

		ope.end_drawing()
	}

	ope.destroy_shape(&shape)
	ope.cleanup()
}
