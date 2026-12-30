package ope

import vk "vendor:vulkan"

@(private)
create_sync_objects :: proc() {
	semephore_create_info := vk.SemaphoreCreateInfo {
		sType = .SEMAPHORE_CREATE_INFO,
	}

	for i in 0 ..< len(vk_context.swapchain_images) {
		render_semaphore: vk.Semaphore
		vk_check(
			vk.CreateSemaphore(
				vk_context.device.vk_device,
				&semephore_create_info,
				nil,
				&render_semaphore,
			),
			"unable to create semaphore",
		)

		append(&vk_context.render_semaphores, render_semaphore)
	}

	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		vk_check(
			vk.CreateSemaphore(
				vk_context.device.vk_device,
				&semephore_create_info,
				nil,
				&vk_context.present_semaphores[i],
			),
			"unable to create semaphore",
		)
		vk_check(
			vk.CreateFence(
				vk_context.device.vk_device,
				&vk.FenceCreateInfo{sType = .FENCE_CREATE_INFO, flags = {.SIGNALED}},
				nil,
				&vk_context.draw_fences[i],
			),
			"unable to create fence",
		)
	}
}
