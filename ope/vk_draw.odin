package ope

import "core:math/linalg"

import vma "../lib/vma"
import vk "vendor:vulkan"

@(private)
begin_draw_frame :: proc() -> (u32, bool) {
	vk_check(
		vk.WaitForFences(
			vk_context.device.vk_device,
			1,
			&vk_context.draw_fences[vk_context.frame_index],
			true,
			max(u64),
		),
		"unable to wait for fence",
	)

	update_uniform_buffer()

	image_index: u32
	result := vk.AcquireNextImageKHR(
		vk_context.device.vk_device,
		vk_context.swapchain.vk_swapchain,
		max(u64),
		vk_context.present_semaphores[vk_context.frame_index],
		{},
		&image_index,
	)

	if result == .ERROR_OUT_OF_DATE_KHR {
		recreate_swapchain()
		return 0, false
	}
	if result != .SUCCESS && result != .SUBOPTIMAL_KHR {
		assert(result == .TIMEOUT || result == .NOT_READY, "failed to acquire swapchain image")
	}

	vk.ResetFences(vk_context.device.vk_device, 1, &vk_context.draw_fences[vk_context.frame_index])

	vk.ResetCommandBuffer(vk_context.command_buffers[vk_context.frame_index], {})

	begin_record_command_buffer(image_index)

	return image_index, true
}

@(private)
end_draw_frame :: proc(image_index: u32) {

	end_record_command_buffer(image_index)

	wait_destination_stage_mask: vk.PipelineStageFlags = {.COLOR_ATTACHMENT_OUTPUT}

	submit_info := vk.SubmitInfo {
		sType                = .SUBMIT_INFO,
		waitSemaphoreCount   = 1,
		pWaitSemaphores      = &vk_context.present_semaphores[vk_context.frame_index],
		pWaitDstStageMask    = &wait_destination_stage_mask,
		commandBufferCount   = 1,
		pCommandBuffers      = &vk_context.command_buffers[vk_context.frame_index],
		signalSemaphoreCount = 1,
		pSignalSemaphores    = &vk_context.render_semaphores[image_index],
	}

	vk_check(
		vk.QueueSubmit(
			vk_context.graphics_queue,
			1,
			&submit_info,
			vk_context.draw_fences[vk_context.frame_index],
		),
		"unable to submit graphics queue",
	)

	idx := image_index
	present_info := vk.PresentInfoKHR {
		sType              = .PRESENT_INFO_KHR,
		waitSemaphoreCount = 1,
		pWaitSemaphores    = &vk_context.render_semaphores[image_index],
		swapchainCount     = 1,
		pSwapchains        = &vk_context.swapchain.vk_swapchain,
		pImageIndices      = &idx,
	}

	result := vk.QueuePresentKHR(vk_context.graphics_queue, &present_info)
	if result == .SUBOPTIMAL_KHR || result == .ERROR_OUT_OF_DATE_KHR || vk_context.frambuffer_resized {
		vk_context.frambuffer_resized = false
		recreate_swapchain()
	} else {
		vk_check(result, "unable to present queue")
	}

	vk_context.frame_index = (vk_context.frame_index + 1) % MAX_FRAMES_IN_FLIGHT
}

@(private)
begin_record_command_buffer :: proc(image_index: u32) {
	vk.BeginCommandBuffer(
		vk_context.command_buffers[vk_context.frame_index],
		&vk.CommandBufferBeginInfo{sType = .COMMAND_BUFFER_BEGIN_INFO},
	)

	transition_image_layout(
		vk_context.swapchain_images[image_index],
		.UNDEFINED,
		.COLOR_ATTACHMENT_OPTIMAL,
		{},
		{.COLOR_ATTACHMENT_WRITE},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.COLOR},
		1,
	)

	transition_image_layout(
		vk_context.color_image,
		.UNDEFINED,
		.COLOR_ATTACHMENT_OPTIMAL,
		{.COLOR_ATTACHMENT_WRITE},
		{.COLOR_ATTACHMENT_WRITE},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.COLOR},
		1,
	)

	transition_image_layout(
		vk_context.depth_image,
		.UNDEFINED,
		.DEPTH_ATTACHMENT_OPTIMAL,
		{.DEPTH_STENCIL_ATTACHMENT_WRITE},
		{.DEPTH_STENCIL_ATTACHMENT_WRITE},
		{.EARLY_FRAGMENT_TESTS, .LATE_FRAGMENT_TESTS},
		{.EARLY_FRAGMENT_TESTS, .LATE_FRAGMENT_TESTS},
		{.DEPTH},
		1,
	)

	clear_color := vk.ClearValue {
		color = {float32 = {0, 0, 0, 1}},
	}

	attachment_info := vk.RenderingAttachmentInfo {
		sType              = .RENDERING_ATTACHMENT_INFO,
		imageView          = vk_context.color_image_view,
		imageLayout        = .COLOR_ATTACHMENT_OPTIMAL,
		resolveMode        = {.AVERAGE},
		resolveImageView   = vk_context.swapchain_image_views[image_index],
		resolveImageLayout = .COLOR_ATTACHMENT_OPTIMAL,
		loadOp             = .CLEAR,
		storeOp            = .STORE,
		clearValue         = clear_color,
	}

	clear_depth := vk.ClearValue {
		depthStencil = vk.ClearDepthStencilValue{1, 0},
	}

	depth_attachment_info := vk.RenderingAttachmentInfo {
		sType       = .RENDERING_ATTACHMENT_INFO,
		imageView   = vk_context.depth_image_view,
		imageLayout = .DEPTH_STENCIL_ATTACHMENT_OPTIMAL,
		loadOp      = .CLEAR,
		storeOp     = .DONT_CARE,
		clearValue  = clear_depth,
	}

	rendering_info := vk.RenderingInfo {
		sType = .RENDERING_INFO,
		renderArea = {offset = {0, 0}, extent = vk_context.swapchain.vk_extent},
		layerCount = 1,
		colorAttachmentCount = 1,
		pColorAttachments = &attachment_info,
		pDepthAttachment = &depth_attachment_info,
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

	vk.CmdBindDescriptorSets(
		command_buffer(),
		.GRAPHICS,
		vk_context.pipeline_layout,
		0,
		1,
		&vk_context.descriptor_sets[vk_context.frame_index],
		0,
		nil,
	)
}

@(private)
end_record_command_buffer :: proc(image_index: u32) {
	vk.CmdEndRendering(vk_context.command_buffers[vk_context.frame_index])

	transition_image_layout(
		vk_context.swapchain_images[image_index],
		.COLOR_ATTACHMENT_OPTIMAL,
		.PRESENT_SRC_KHR,
		{.COLOR_ATTACHMENT_WRITE},
		{},
		{.COLOR_ATTACHMENT_OUTPUT},
		{.BOTTOM_OF_PIPE},
		{.COLOR},
		1,
	)

	vk.EndCommandBuffer(vk_context.command_buffers[vk_context.frame_index])
}

@(private)
update_uniform_buffer :: proc() {
	view := get_view(&ope_context.camera)

	fov: f32 = 45
	near: f32 = 0.1
	far: f32 = 100
	proj := linalg.matrix4_perspective_f32(
		f32(linalg.to_radians(fov)),
		f32(vk_context.swapchain.vk_extent.width) / f32(vk_context.swapchain.vk_extent.height),
		near,
		far,
	)
	proj[1, 1] *= -1
	// proj[2, 2] = far / (near - far)
	// proj[2, 3] = (near * far) / (near - far)

	ubo := UBO {
		vp = proj * view,
	}

	vma.CopyMemoryToAllocation(
		vk_context.allocator,
		&ubo,
		vk_context.uniform_buffers_allocations[vk_context.frame_index],
		0,
		size_of(UBO),
	)
}
