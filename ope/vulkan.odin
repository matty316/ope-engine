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
	window:                ^sdl.Window,
	instance:              vkb.Instance,
	physical_device:       vkb.Physical_Device,
	device:                vkb.Device,
	surface:               vk.SurfaceKHR,
	debug_messenger:       vk.DebugUtilsMessengerEXT,
	swapchain:             vkb.Swapchain,
	swapchain_images:      []vk.Image,
	swapchain_image_views: []vk.ImageView,
	graphics_queue:        vk.Queue,
	present_queue:         vk.Queue,
}

@(private)
vk_context: VkContext

@(private)
init_vulkan :: proc() {
	init_device()
	get_queues()
	create_swapchain()
}

@(private)
init_device :: proc() {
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
	check(vkb.instance_builder_build(&builder, &vk_context.instance), "unable to create instance")

	vk_context.debug_messenger = vk_context.instance.vk_debug_messenger

	sdl.Vulkan_CreateSurface(
		vk_context.window,
		vk_context.instance.vk_instance,
		nil,
		&vk_context.surface,
	)

	features_11 := vk.PhysicalDeviceVulkan11Features {
		sType                = .PHYSICAL_DEVICE_VULKAN_1_1_FEATURES,
		shaderDrawParameters = true,
		storageInputOutput16 = false,
	}

	features_13 := vk.PhysicalDeviceVulkan13Features {
		sType            = .PHYSICAL_DEVICE_VULKAN_1_3_FEATURES,
		dynamicRendering = true,
	}

	features_dynamic_state := vk.PhysicalDeviceExtendedDynamicStateFeaturesEXT {
		sType                = .PHYSICAL_DEVICE_EXTENDED_DYNAMIC_STATE_FEATURES_EXT,
		extendedDynamicState = true,
	}

	selector: vkb.Physical_Device_Selector
	vkb.physical_device_selector_init(&selector, vk_context.instance)
	defer vkb.physical_device_selector_uninit(&selector)

	vkb.physical_device_selector_set_minimum_version(&selector, vk.API_VERSION_1_3)
	vkb.physical_device_selector_set_required_features_11(&selector, features_11)
	vkb.physical_device_selector_set_required_features_13(&selector, features_13)
	vkb.physical_device_selector_add_required_extension_features(&selector, features_dynamic_state)
	vkb.physical_device_selector_set_surface(&selector, vk_context.surface)

	check(
		vkb.physical_device_selector_select(&selector, &vk_context.physical_device),
		"unable to select physical device",
	)

	device_builder: vkb.Device_Builder
	vkb.device_builder_init(&device_builder)
	defer vkb.device_builder_uninit(&device_builder)

	check(
		vkb.device_builder_build(&device_builder, &vk_context.physical_device, &vk_context.device),
		"unable to create device",
	)
}

@(private)
create_swapchain :: proc() {
	builder: vkb.Swapchain_Builder
	vkb.swapchain_builder_init(&builder, vk_context.device, vk_context.surface)

	swapchain_image_format := vk.Format.B8G8R8A8_UNORM

	vkb.swapchain_builder_set_desired_format(
		&builder,
		vk.SurfaceFormatKHR{format = swapchain_image_format, colorSpace = .SRGB_NONLINEAR},
	)
	vkb.swapchain_builder_set_desired_present_mode(&builder, vk.PresentModeKHR.FIFO)
	vkb.swapchain_builder_set_desired_extent(&builder, SCREEN_WIDTH, SCREEN_HEIGHT)
	vkb.swapchain_builder_add_image_usage_flags(&builder, {vk.ImageUsageFlag.TRANSFER_DST})

	check(
		vkb.swapchain_builder_build(&builder, &vk_context.swapchain),
		"unable to create swapchain",
	)

	swapchain_image_err: vkb.Error
	vk_context.swapchain_images, swapchain_image_err = vkb.swapchain_get_images(
		vk_context.swapchain,
	)
	check(swapchain_image_err, "cannot get swapchain images")
}

@(private)
destroy_swapchain :: proc() {
	vkb.destroy_swapchain(&vk_context.swapchain)
}

@(private)
get_queues :: proc() {
	graphics_queue, graphics_queue_err := vkb.device_get_queue(vk_context.device, .Graphics)
	check(graphics_queue_err, "unable to get graphics queue")

	present_queue, present_queue_err := vkb.device_get_queue(vk_context.device, .Present)
	check(present_queue_err, "unable to get presentation queue")

	vk_context.graphics_queue = graphics_queue
	vk_context.present_queue = present_queue
}

@(private)
vk_cleanup :: proc() {
	destroy_swapchain()
	vk.DestroySurfaceKHR(vk_context.instance.vk_instance, vk_context.surface, nil)
	vkb.destroy_physical_device(&vk_context.physical_device)
	vkb.destroy_device(&vk_context.device)
	vkb.destroy_instance(&vk_context.instance)
	sdl.DestroyWindow(vk_context.window)
}

@(private)
vk_check :: proc(result: vk.Result, message: string) {
	if result != .SUCCESS {
		fmt.eprintln(message)
		os.exit(1)
	}
}

@(private)
check :: proc(err: vkb.Error, message: string) {
	if err != nil {
		fmt.eprintfln("%s: %#v", message, err)
		os.exit(1)
	}
}
