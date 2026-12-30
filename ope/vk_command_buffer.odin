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
