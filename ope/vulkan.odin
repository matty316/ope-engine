package ope

import "core:fmt"
import "core:os"

import vkb "../lib/vkb"
import sdl "vendor:sdl3"
import vk "vendor:vulkan"

SCREEN_WIDTH :: 800
SCREEN_HEIGHT :: 600

@(private)
VkContext :: struct {
	window:          ^sdl.Window,
	instance:        vkb.Instance,
	surface:         vk.SurfaceKHR,
	physical_device: vkb.Physical_Device,
	device:          vkb.Device,
}

@(private)
vk_context: VkContext

@(private)
init_vulkan :: proc() {
	create_instance()
}

@(private)
create_instance :: proc() {
	sdl_ok := sdl.Init({.VIDEO, .AUDIO, .GAMEPAD})
	assert(sdl_ok)

	vk_context.window = sdl.CreateWindow("ope", SCREEN_WIDTH, SCREEN_HEIGHT, nil)

	builder: vkb.Instance_Builder
	vkb.instance_builder_init(&builder)
	defer vkb.instance_builder_uninit(&builder)

	vkb.instance_builder_require_api_version(&builder, vk.API_VERSION_1_3)
	when ODIN_DEBUG {
		vkb.instance_builder_enable_validation_layers(&builder)
		vkb.instance_builder_use_default_debug_messenger(&builder)
	}
	instance_err := vkb.instance_builder_build(&builder, &vk_context.instance)
	if instance_err != nil {
		fmt.eprintfln("Failed to build instance: %#v", instance_err)
		os.exit(1)
	}

	sdl.Vulkan_CreateSurface(
		vk_context.window,
		vk_context.instance.vk_instance,
		nil,
		&vk_context.surface,
	)

	selector: vkb.Physical_Device_Selector
	vkb.physical_device_selector_init(&selector, vk_context.instance)
	defer vkb.physical_device_selector_uninit(&selector)

	vkb.physical_device_selector_set_surface(&selector, vk_context.surface)

	vkb.physical_device_selector_set_minimum_version(&selector, vk.API_VERSION_1_3)

	vkb_physical_device_err := vkb.physical_device_selector_select(
		&selector,
		&vk_context.physical_device,
	)
	if vkb_physical_device_err != nil {
		fmt.eprintfln("Failed to select physical device: %#v", vkb_physical_device_err)
		os.exit(1)
	}

	device_builder: vkb.Device_Builder
	vkb.device_builder_init(&device_builder)
	defer vkb.device_builder_uninit(&device_builder)

	vkb_device_err := vkb.device_builder_build(
		&device_builder,
		&vk_context.physical_device,
		&vk_context.device,
	)
	if vkb_device_err != nil {
		fmt.eprintfln("Failed to get logical device: %#v", vkb_device_err)
		os.exit(1)
	}
}

@(private)
vk_cleanup :: proc() {
	vkb.destroy_device(&vk_context.device)
	vkb.destroy_physical_device(&vk_context.physical_device)
	vkb.destroy_instance(&vk_context.instance)
}

@(private)
vk_check :: proc(result: vk.Result, message: string) {
	if result != .SUCCESS {
		fmt.eprintln(message)
		os.exit(1)
	}
}
