package ope

import vkb "../lib/vkb"
import vk "vendor:vulkan"

@(private)
create_command_buffer :: proc() {
	alloc_info := vk.CommandBufferAllocateInfo {
		sType              = .COMMAND_BUFFER_ALLOCATE_INFO,
		commandPool        = vk_context.command_pool,
		level              = .PRIMARY,
		commandBufferCount = 1,
	}

	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		vk_check(
			vk.AllocateCommandBuffers(
				vk_context.device.vk_device,
				&alloc_info,
				&vk_context.command_buffers[i],
			),
			"unable to create command buffer",
		)
	}
}

@(private)
create_command_pool :: proc() {
	queue_family_index, queue_family_err := vkb.device_get_queue_index(
		vk_context.device,
		.Graphics,
	)
	check(queue_family_err, "unable to get queue family index for graphics")

	command_pool_create_info := vk.CommandPoolCreateInfo {
		sType            = .COMMAND_POOL_CREATE_INFO,
		flags            = {.RESET_COMMAND_BUFFER},
		queueFamilyIndex = queue_family_index,
	}

	vk_check(
		vk.CreateCommandPool(
			vk_context.device.vk_device,
			&command_pool_create_info,
			nil,
			&vk_context.command_pool,
		),
		"unable to create command pool",
	)
}

@(private)
record_command_buffer :: proc(image_index: u32) {
	vk.BeginCommandBuffer(
		vk_context.command_buffers[vk_context.frame_index],
		&vk.CommandBufferBeginInfo{sType = .COMMAND_BUFFER_BEGIN_INFO},
	)

	transition_image_layout(
		image_index,
		.UNDEFINED,
		.COLOR_ATTACHMENT_OPTIMAL,
		{},
		{.COLOR_ATTACHMENT_WRITE},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.COLOR_ATTACHMENT_OUTPUT},
	)

	clear_color := vk.ClearValue {
		color = {float32 = {0, 0, 0, 1}},
	}

	attachment_info := vk.RenderingAttachmentInfo {
		sType       = .RENDERING_ATTACHMENT_INFO,
		imageView   = vk_context.swapchain_image_views[image_index],
		imageLayout = .COLOR_ATTACHMENT_OPTIMAL,
		loadOp      = .CLEAR,
		storeOp     = .STORE,
		clearValue  = clear_color,
	}

	rendering_info := vk.RenderingInfo {
		sType = .RENDERING_INFO,
		renderArea = {offset = {0, 0}, extent = vk_context.swapchain.vk_extent},
		layerCount = 1,
		colorAttachmentCount = 1,
		pColorAttachments = &attachment_info,
	}

	vk.CmdBeginRendering(vk_context.command_buffers[vk_context.frame_index], &rendering_info)

	vk.CmdBindPipeline(
		vk_context.command_buffers[vk_context.frame_index],
		.GRAPHICS,
		vk_context.graphics_pipeline,
	)

	vk.CmdSetViewport(
		vk_context.command_buffers[vk_context.frame_index],
		0,
		1,
		&vk.Viewport {
			x = 0,
			y = 0,
			width = f32(vk_context.swapchain.vk_extent.width),
			height = f32(vk_context.swapchain.vk_extent.height),
			minDepth = 0,
			maxDepth = 1,
		},
	)

	vk.CmdSetScissor(
		vk_context.command_buffers[vk_context.frame_index],
		0,
		1,
		&vk.Rect2D{extent = vk_context.swapchain.vk_extent, offset = {0, 0}},
	)

	vk.CmdDraw(vk_context.command_buffers[vk_context.frame_index], 3, 1, 0, 0)

	vk.CmdEndRendering(vk_context.command_buffers[vk_context.frame_index])

	transition_image_layout(
		image_index,
		.COLOR_ATTACHMENT_OPTIMAL,
		.PRESENT_SRC_KHR,
		{.COLOR_ATTACHMENT_WRITE},
		{},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.BOTTOM_OF_PIPE},
	)

	vk.EndCommandBuffer(vk_context.command_buffers[vk_context.frame_index])
}
