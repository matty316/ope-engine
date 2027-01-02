package ope

import vkb "../lib/vkb"
import sdl "vendor:sdl3"
import vk "vendor:vulkan"
import vma "../lib/vma"

@(private)
create_swapchain :: proc() {
	builder: vkb.Swapchain_Builder
	vkb.swapchain_builder_init(&builder, vk_context.device, vk_context.surface)

	swapchain_image_format := vk.Format.B8G8R8A8_SRGB

	vkb.swapchain_builder_set_desired_format(
		&builder,
		vk.SurfaceFormatKHR{format = swapchain_image_format, colorSpace = .SRGB_NONLINEAR},
	)
	vkb.swapchain_builder_set_desired_present_mode(&builder, vk.PresentModeKHR.FIFO)
	w, h: i32
	sdl.GetWindowSizeInPixels(ope_context.window, &w, &h)

	vkb.swapchain_builder_set_desired_extent(&builder, u32(w), u32(h))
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
	for i in 0 ..< len(vk_context.swapchain_images) {
		vk.DestroyImageView(vk_context.device.vk_device, vk_context.swapchain_image_views[i], nil)
	}
}

@(private)
recreate_swapchain :: proc() {
	w, h: i32
	sdl.GetWindowSizeInPixels(ope_context.window, &w, &h)

	for w == 0 || h == 0 && ope_context.should_close {
		sdl.GetWindowSize(ope_context.window, &w, &h)
		event: sdl.Event
		_ = sdl.WaitEvent(&event)
	}
	if ope_context.should_close {
		return
	}

	vk.DeviceWaitIdle(vk_context.device.vk_device)

	destroy_swapchain()
	vk.DestroyImageView(device(), vk_context.color_image_view, nil)
	vma.DestroyImage(vk_context.allocator, vk_context.color_image, vk_context.color_image_alloc)
	vk.DestroyImageView(device(), vk_context.depth_image_view, nil)
	vma.DestroyImage(vk_context.allocator, vk_context.depth_image, vk_context.depth_image_alloc)

	create_swapchain()
	create_image_views()
	create_depth_resources()
	create_color_resources()
}
