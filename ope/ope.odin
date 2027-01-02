package ope

import "core:fmt"
import "core:os"

import sdl "vendor:sdl3"
import stbi "vendor:stb/image"

SCREEN_WIDTH :: 800
SCREEN_HEIGHT :: 600

Key :: sdl.Scancode
GamepadButton :: sdl.GamepadButton
GamepadAxis :: sdl.GamepadAxis

Backend :: enum {
	Vulkan,
	Metal,
}

@(private)
OpeContext :: struct {
	backend:          Backend,
	window:           ^sdl.Window,
	should_close:     bool,
	image_index:      u32,
	begin_drawing_ok: bool,
	camera:           Camera,
	gamepad:          ^sdl.Gamepad,
	delta_time:       f32,
	last_counter:     u64,
	floor:            Shape,
	mouse_rel:        [2]f32,
	white_texture:    Texture,
	black_texture:    Texture,
}

@(private)
ope_context: OpeContext

init :: proc(b: Maybe(Backend) = nil, fullscreen := true) {
	if b == nil {
		when ODIN_OS == .Darwin {
			ope_context.backend = .Metal
		} else {
			ope_context.backend = .Vulkan
		}
	} else {
		ope_context.backend = b.(Backend)
	}

	if backend(.Metal) {
		when ODIN_OS != .Darwin {
			fmt.println("ope, metal is only available on apple platforms. switching to vulkan")
			ope_context.backend = .Vulkan
		}
	}

	if backend(.Vulkan) {
		fmt.println("vulkan selected")
	} else {
		fmt.println("metal selected")
	}

	ope_context.should_close = false
	ope_context.camera = camera()
	stbi.set_flip_vertically_on_load(1)

	sdl_ok := sdl.Init({.VIDEO, .AUDIO, .GAMEPAD})

	assert(sdl_ok)

	flags: sdl.WindowFlags = {
		ope_context.backend == .Vulkan ? .VULKAN : .METAL,
		.RESIZABLE,
		.HIGH_PIXEL_DENSITY,
	}

	if fullscreen {
		flags += {.FULLSCREEN}
	}

	ope_context.window = sdl.CreateWindow("ope", SCREEN_WIDTH, SCREEN_HEIGHT, flags)
	if ope_context.window == nil {
		fmt.eprintfln("SDL Error: %s", sdl.GetError())
		os.exit(1)
	}

	rel_mode_ok := sdl.SetWindowRelativeMouseMode(window(), true)
	assert(rel_mode_ok)

	if backend(.Vulkan) do init_vulkan()
	when ODIN_OS == .Darwin {
		if backend(.Metal) do init_metal()
	}

	ope_context.floor = init_quad()
	ope_context.white_texture = load_texture("../textures/white.png")
	ope_context.black_texture = load_texture("../textures/black.png")
}

cleanup :: proc() {
	destroy_shape(&ope_context.floor)
	destroy_texture(&ope_context.white_texture)
	destroy_texture(&ope_context.black_texture)
	if backend(.Vulkan) {
		vk_cleanup()
	} else {
		when ODIN_OS == .Darwin {
			mtl_cleanup()
		}
	}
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

	if backend(.Vulkan) {
		ope_context.image_index, ope_context.begin_drawing_ok = begin_draw_frame()
	} else {
		when ODIN_OS == .Darwin {
			mtl_begin_drawing()
		}
	}
}

end_drawing :: proc() {
	if backend(.Vulkan) {
		if ope_context.begin_drawing_ok {
			end_draw_frame(ope_context.image_index)
		}
	} else {
		when ODIN_OS == .Darwin {
			mtl_end_drawing()
		}
	}
}

@(private)
poll_events :: proc() {
	ope_context.mouse_rel = {0, 0}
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
			ope_context.mouse_rel.x += event.motion.xrel
			ope_context.mouse_rel.y += event.motion.yrel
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
		case .WINDOW_RESIZED:
		vk_context.frambuffer_resized = true
		}
	}
}

get_keys :: proc() -> [^]bool {
	return sdl.GetKeyboardState(nil)
}

get_gamepad_button :: proc(b: GamepadButton) -> bool {
	if pad := ope_context.gamepad; pad != nil {
		return sdl.GetGamepadButton(pad, b)
	}
	return false
}

get_gamepad_axis :: proc(a: GamepadAxis) -> f32 {
	if pad := ope_context.gamepad; pad != nil {
		return f32(sdl.GetGamepadAxis(pad, a)) / 32767.0
	}
	return 0.0
}

@(private)
window :: proc() -> ^sdl.Window {
	return ope_context.window
}

@(private)
backend :: proc(b: Backend) -> bool {
	return ope_context.backend == b
}

process_movement :: proc(movement: Movement) {
	process_keyboard(&ope_context.camera, movement, ope_context.delta_time)
}

process_look :: proc(xoffset, yoffset: f32) {
	process_mouse(&ope_context.camera, xoffset, yoffset)
}

delta_time :: proc() -> f32 {
	return ope_context.delta_time
}

mouse_move :: proc() -> [2]f32 {
	return ope_context.mouse_rel
}
