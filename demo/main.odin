package demo

import "../ope"

main :: proc() {
	ope.init()

	for !ope.window_should_close() {
		ope.draw()
	}

	ope.cleanup()
}
