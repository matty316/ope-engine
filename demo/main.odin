package demo

import "../ope"

main :: proc() {
	ope.init()

	shape := ope.init_triangle()

	for !ope.window_should_close() {
		ope.begin_drawing()

		ope.draw_shape(&shape)

		ope.end_drawing()
	}

	ope.destroy_shape(&shape)
	ope.cleanup()
}
