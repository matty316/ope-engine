package ope

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"

import vkb "../lib/vkb"
import vma "../lib/vma"
import sdl "vendor:sdl3"
import vk "vendor:vulkan"

@(private)
init_device :: proc() {
	sdl_ok := sdl.Init({.VIDEO, .AUDIO, .GAMEPAD})

	// annoying mac workaround
	when ODIN_OS == .Darwin {
		loaded := false
		if base := sdl.GetBasePath(); base != nil {
			local_lib, err := filepath.join(
				{string(base), "vulkan", "libvulkan.1.dylib"},
				context.temp_allocator,
			)
			assert(err == nil)
			if os.exists(local_lib) {
				loaded = sdl.Vulkan_LoadLibrary(
					strings.clone_to_cstring(local_lib, context.temp_allocator),
				)
			}
		}
		if !loaded {
			if sdk, ok := os.lookup_env("VULKAN_SDK", context.temp_allocator); ok && len(sdk) > 0 {
				sdk_lib, err := filepath.join(
					{sdk, "lib", "libvulkan.1.dylib"},
					context.temp_allocator,
				)

				assert(err == nil)
				loaded = sdl.Vulkan_LoadLibrary(
					strings.clone_to_cstring(sdk_lib, context.temp_allocator),
				)
			}
		}
		if !loaded {
			sdl.Vulkan_LoadLibrary("/usr/local/lib/libvulkan.1.dylib")
		}
	} else {
		sdl.Vulkan_LoadLibrary(nil)
	}

	assert(sdl_ok)

	vk_context.window = sdl.CreateWindow("ope", SCREEN_WIDTH, SCREEN_HEIGHT, {.VULKAN, .RESIZABLE})
	if vk_context.window == nil {
		fmt.eprintfln("SDL Error: %s", sdl.GetError())
		os.exit(1)
	}
	vk_context.frambuffer_resized = false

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

	surface_ok := sdl.Vulkan_CreateSurface(
		vk_context.window,
		vk_context.instance.vk_instance,
		nil,
		&vk_context.surface,
	)
	if !surface_ok {
		fmt.eprintfln("SDL Error: %s", sdl.GetError())
		os.exit(1)
	}

	features_11 := vk.PhysicalDeviceVulkan11Features {
		sType                = .PHYSICAL_DEVICE_VULKAN_1_1_FEATURES,
		shaderDrawParameters = true,
	}

	features_12 := vk.PhysicalDeviceVulkan12Features {
		sType               = .PHYSICAL_DEVICE_VULKAN_1_2_FEATURES,
		bufferDeviceAddress = true,
	}

	features_13 := vk.PhysicalDeviceVulkan13Features {
		sType            = .PHYSICAL_DEVICE_VULKAN_1_3_FEATURES,
		dynamicRendering = true,
		synchronization2 = true,
	}

	selector: vkb.Physical_Device_Selector
	vkb.physical_device_selector_init(&selector, vk_context.instance)
	defer vkb.physical_device_selector_uninit(&selector)

	vkb.physical_device_selector_set_minimum_version(&selector, vk.API_VERSION_1_3)
	vkb.physical_device_selector_set_surface(&selector, vk_context.surface)

	check(
		vkb.physical_device_selector_select(&selector, &vk_context.physical_device),
		"unable to select physical device",
	)

	device_builder: vkb.Device_Builder
	vkb.device_builder_init(&device_builder)
	defer vkb.device_builder_uninit(&device_builder)

	vkb.device_builder_add_pnext(&device_builder, &features_11)
	vkb.device_builder_add_pnext(&device_builder, &features_12)
	vkb.device_builder_add_pnext(&device_builder, &features_13)

	check(
		vkb.device_builder_build(&device_builder, &vk_context.physical_device, &vk_context.device),
		"unable to create device",
	)

	vma_vulkan_functions := vma.create_vulkan_functions()

	vma_create_info := vma.AllocatorCreateInfo {
		flags            = {.BUFFER_DEVICE_ADDRESS},
		instance         = vk_context.instance.vk_instance,
		physicalDevice   = vk_context.physical_device.vk_physical_device,
		device           = vk_context.device.vk_device,
		pVulkanFunctions = &vma_vulkan_functions,
		vulkanApiVersion = vk.API_VERSION_1_3,
	}

	vk_check(
		vma.CreateAllocator(vma_create_info, &vk_context.allocator),
		"cannot create vma allocator",
	)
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
