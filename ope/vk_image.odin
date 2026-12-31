package ope

import vk "vendor:vulkan"

@(private)
create_image_views :: proc() {
	assert(len(vk_context.swapchain_images) != 0)

	create_info := vk.ImageViewCreateInfo {
		sType = .IMAGE_VIEW_CREATE_INFO,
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

@(private)
transition_image_layout :: proc(
	image_index: u32,
	old_layout: vk.ImageLayout,
	new_layout: vk.ImageLayout,
	src_access_mask: vk.AccessFlags2,
	dst_access_mask: vk.AccessFlags2,
	src_stage_mask: vk.PipelineStageFlags2,
	dst_stage_mask: vk.PipelineStageFlags2,
) {
	barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		srcStageMask = src_stage_mask,
		srcAccessMask = src_access_mask,
		dstStageMask = dst_stage_mask,
		dstAccessMask = dst_access_mask,
		oldLayout = old_layout,
		newLayout = new_layout,
		srcQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		dstQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		image = vk_context.swapchain_images[image_index],
		subresourceRange = {
			aspectMask = {.COLOR},
			baseMipLevel = 0,
			levelCount = 1,
			baseArrayLayer = 0,
			layerCount = 1,
		},
	}

	dependency_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		dependencyFlags         = {},
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &barrier,
	}

	vk.CmdPipelineBarrier2(vk_context.command_buffers[vk_context.frame_index], &dependency_info)
}
