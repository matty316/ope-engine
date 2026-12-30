package ope

import sdl "vendor:sdl3"

SCREEN_WIDTH :: 800
SCREEN_HEIGHT :: 600

@(private)
OpeContext :: struct {
	should_close:     bool,
	image_index:      u32,
	begin_drawing_ok: bool,
}

@(private)
ope_context: OpeContext

init :: proc() {
	ope_context.should_close = false
	init_vulkan()
}

cleanup :: proc() {
	vk_cleanup()
}

window_should_close :: proc() -> bool {
	return ope_context.should_close
}

begin_drawing :: proc() {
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

	ope_context.image_index, ope_context.begin_drawing_ok = begin_draw_frame()
}

end_drawing :: proc() {
	if ope_context.begin_drawing_ok {
		end_draw_frame(ope_context.image_index)
	}
}
