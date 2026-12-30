package ope

import vk "vendor:vulkan"

@(private)
draw_frame :: proc() {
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
		return
	}
	if result != .SUCCESS && result != .SUBOPTIMAL_KHR {
		assert(result == .TIMEOUT || result == .NOT_READY, "failed to acquire swapchain image")
	}

	vk.ResetFences(vk_context.device.vk_device, 1, &vk_context.draw_fences[vk_context.frame_index])

	vk.ResetCommandBuffer(vk_context.command_buffers[vk_context.frame_index], {})
	record_command_buffer(image_index)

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

	present_info := vk.PresentInfoKHR {
		sType              = .PRESENT_INFO_KHR,
		waitSemaphoreCount = 1,
		pWaitSemaphores    = &vk_context.render_semaphores[image_index],
		swapchainCount     = 1,
		pSwapchains        = &vk_context.swapchain.vk_swapchain,
		pImageIndices      = &image_index,
	}

	result = vk.QueuePresentKHR(vk_context.graphics_queue, &present_info)
	if (result == .SUBOPTIMAL_KHR) || (result == .ERROR_OUT_OF_DATE_KHR) {
		vk_context.frambuffer_resized = false
		recreate_swapchain()
	} else {
		vk_check(result, "unable to present queue")
	}

	vk_context.frame_index = (vk_context.frame_index + 1) % MAX_FRAMES_IN_FLIGHT
}
