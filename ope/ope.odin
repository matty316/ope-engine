package ope

import sdl "vendor:sdl3"

SCREEN_WIDTH :: 800
SCREEN_HEIGHT :: 600

@(private)
OpeContext :: struct {
	should_close: bool,
}

@(private)
ope_context: OpeContext

init :: proc() {
	ope_context.should_close = false
	init_vulkan()
}

draw :: proc() {
	event: sdl.Event
	for sdl.PollEvent(&event) {
		#partial switch event.type {
		case .QUIT:
			ope_context.should_close = true
		case .KEY_DOWN:
			if event.key.scancode == .ESCAPE do ope_context.should_close = true
		case .WINDOW_RESIZED:
			vk_context.frambuffer_resized = true
		}
	}

	draw_frame()
}

cleanup :: proc() {
	vk_cleanup()
}

window_should_close :: proc() -> bool {
	return ope_context.should_close
}
