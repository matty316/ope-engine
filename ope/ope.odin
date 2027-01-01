package ope

import "core:fmt"
import "core:math/linalg"
import "core:os"

import sdl "vendor:sdl3"
import stbi "vendor:stb/image"

SCREEN_WIDTH :: 800
SCREEN_HEIGHT :: 600

@(private)
OpeContext :: struct {
	window:           ^sdl.Window,
	should_close:     bool,
	image_index:      u32,
	begin_drawing_ok: bool,
	camera:           Camera,
	gamepad:          ^sdl.Gamepad,
	look_sensitivity: f32,
	delta_time:       f32,
	last_counter:     u64,
	floor:            Shape,
}

@(private)
ope_context: OpeContext

init :: proc() {
	ope_context.should_close = false
	ope_context.look_sensitivity = 1000
	ope_context.camera = camera()
	stbi.set_flip_vertically_on_load(1)

	sdl_ok := sdl.Init({.VIDEO, .AUDIO, .GAMEPAD})

	assert(sdl_ok)

	ope_context.window = sdl.CreateWindow(
		"ope",
		SCREEN_WIDTH,
		SCREEN_HEIGHT,
		{.VULKAN, .RESIZABLE, .HIGH_PIXEL_DENSITY},
	)
	if ope_context.window == nil {
		fmt.eprintfln("SDL Error: %s", sdl.GetError())
		os.exit(1)
	}

	rel_mode_ok := sdl.SetWindowRelativeMouseMode(window(), true)
	assert(rel_mode_ok)

	init_vulkan()

	ope_context.floor = init_quad()
}

cleanup :: proc() {
	destroy_shape(&ope_context.floor)
	vk_cleanup()
	sdl.DestroyWindow(ope_context.window)
}

window_should_close :: proc() -> bool {
	return ope_context.should_close
}

begin_drawing :: proc() {
	now := sdl.GetPerformanceCounter()
	ope_context.delta_time =
		f32(now - ope_context.last_counter) / f32(sdl.GetPerformanceFrequency())
	ope_context.last_counter = now
	poll_events()
	process_inputs()

	ope_context.image_index, ope_context.begin_drawing_ok = begin_draw_frame()
}

end_drawing :: proc() {
	if ope_context.begin_drawing_ok {
		end_draw_frame(ope_context.image_index)
	}
}

@(private)
poll_events :: proc() {
	event: sdl.Event
	for sdl.PollEvent(&event) {
		#partial switch event.type {
		case .QUIT:
			ope_context.should_close = true
		case .KEY_DOWN:
			if event.key.key == sdl.K_ESCAPE {
				ope_context.should_close = true
			}
		case .MOUSE_MOTION:
			process_mouse(&ope_context.camera, event.motion.xrel, event.motion.yrel)
		case .GAMEPAD_ADDED:
			if ope_context.gamepad == nil {
				ope_context.gamepad = sdl.OpenGamepad(event.gdevice.which)
			}
		case .GAMEPAD_REMOVED:
			if ope_context.gamepad != nil &&
			   sdl.GetGamepadID(ope_context.gamepad) == event.gdevice.which {
				sdl.CloseGamepad(ope_context.gamepad)
				ope_context.gamepad = nil
			}
		}
	}
}

@(private)
process_inputs :: proc() {
	keys := sdl.GetKeyboardState(nil)
	movement: Movement
	if keys[sdl.Scancode.W] do movement += {.Forward}
	if keys[sdl.Scancode.S] do movement += {.Backward}
	if keys[sdl.Scancode.A] do movement += {.Left}
	if keys[sdl.Scancode.D] do movement += {.Right}

	if pad := ope_context.gamepad; pad != nil {
		if sdl.GetGamepadButton(pad, .DPAD_UP) do movement += {.Forward}
		if sdl.GetGamepadButton(pad, .DPAD_DOWN) do movement += {.Backward}
		if sdl.GetGamepadButton(pad, .DPAD_LEFT) do movement += {.Left}
		if sdl.GetGamepadButton(pad, .DPAD_RIGHT) do movement += {.Right}

		DEADZONE :: 0.15
		lx := f32(sdl.GetGamepadAxis(pad, .LEFTX)) / 32767.0
		ly := f32(sdl.GetGamepadAxis(pad, .LEFTY)) / 32767.0
		if ly < -DEADZONE do movement += {.Forward}
		if ly > DEADZONE do movement += {.Backward}
		if lx < -DEADZONE do movement += {.Left}
		if lx > DEADZONE do movement += {.Right}

		rx := f32(sdl.GetGamepadAxis(pad, .RIGHTX)) / 32767.0
		ry := f32(sdl.GetGamepadAxis(pad, .RIGHTY)) / 32767.0

		mag := linalg.length([2]f32{rx, ry})
		if mag > DEADZONE {
			scale := (mag - DEADZONE) / (1.0 - DEADZONE) / mag
			rx *= scale
			ry *= scale

			xoffset := rx * ope_context.look_sensitivity * ope_context.delta_time
			yoffset := ry * ope_context.look_sensitivity * ope_context.delta_time
			process_mouse(&ope_context.camera, xoffset, yoffset)
		}
	}

	process_keyboard(&ope_context.camera, movement, ope_context.delta_time)
}

@(private)
window :: proc() -> ^sdl.Window {
	return ope_context.window
}
