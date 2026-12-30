package ope

import vk "vendor:vulkan"

create_image_views :: proc() {
	assert(len(vk_context.swapchain_images) == 0)

	create_info := vk.ImageViewCreateInfo {
		viewType = .D2,
		format = vk_context.swapchain.vk_image_format,
		subresourceRange = {aspectMask = {.COLOR}, levelCount = 1, layerCount = 1},
	}

	image_views: [dynamic]vk.ImageView
	for image in vk_context.swapchain_images {
		create_info.image = image
		image_view: vk.ImageView
		vk_check(
			vk.CreateImageView(vk_context.device.vk_device, &create_info, nil, &image_view),
			"unable to create image view",
		)
		append(&image_views, image_view)
	}
	vk_context.swapchain_image_views = image_views[:]
}
