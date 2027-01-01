package ope

import vma "../lib/vma"
import vk "vendor:vulkan"

@(private)
UBO :: struct {
	vp: matrix[4, 4]f32,
}

@(private)
create_vertex_buffer :: proc(vertices: []Vertex) -> (buffer: vk.Buffer) {
	size := size_of(Vertex) * len(vertices)
	buffer_info := vk.BufferCreateInfo {
		sType = .BUFFER_CREATE_INFO,
		size  = vk.DeviceSize(size),
		usage = {.VERTEX_BUFFER, .TRANSFER_DST},
	}

	alloc_info := vma.AllocationCreateInfo {
		usage = .AUTO,
		flags = {.HOST_ACCESS_SEQUENTIAL_WRITE},
	}

	allocation: vma.Allocation
	vma.CreateBuffer(vk_context.allocator, buffer_info, alloc_info, &buffer, &allocation, nil)

	vma.CopyMemoryToAllocation(
		vk_context.allocator,
		raw_data(vertices),
		allocation,
		0,
		vk.DeviceSize(size),
	)
	return
}

@(private)
create_index_buffer :: proc(indices: []u16) -> (buffer: vk.Buffer) {
	size := size_of(u16) * len(indices)
	buffer_info := vk.BufferCreateInfo {
		sType = .BUFFER_CREATE_INFO,
		size  = vk.DeviceSize(size),
		usage = {.INDEX_BUFFER, .TRANSFER_DST},
	}

	alloc_info := vma.AllocationCreateInfo {
		usage = .AUTO,
		flags = {.HOST_ACCESS_SEQUENTIAL_WRITE},
	}

	allocation: vma.Allocation
	vma.CreateBuffer(vk_context.allocator, buffer_info, alloc_info, &buffer, &allocation, nil)

	vma.CopyMemoryToAllocation(
		vk_context.allocator,
		raw_data(indices),
		allocation,
		0,
		vk.DeviceSize(size),
	)
	return
}

@(private)
begin_single_time_commands :: proc() -> vk.CommandBuffer {
	alloc_info := vk.CommandBufferAllocateInfo {
		sType              = .COMMAND_BUFFER_ALLOCATE_INFO,
		level              = .PRIMARY,
		commandPool        = vk_context.command_pool,
		commandBufferCount = 1,
	}

	cmd_buf: vk.CommandBuffer
	vk.AllocateCommandBuffers(vk_context.device.vk_device, &alloc_info, &cmd_buf)

	begin_info := vk.CommandBufferBeginInfo {
		sType = .COMMAND_BUFFER_BEGIN_INFO,
		flags = {.ONE_TIME_SUBMIT},
	}

	vk.BeginCommandBuffer(cmd_buf, &begin_info)

	return cmd_buf
}

@(private)
end_single_time_commands :: proc(command_buffer: vk.CommandBuffer) {
	cmd_buf := command_buffer
	vk.EndCommandBuffer(cmd_buf)

	submit_info := vk.SubmitInfo {
		sType              = .SUBMIT_INFO,
		commandBufferCount = 1,
		pCommandBuffers    = &cmd_buf,
	}

	vk.QueueSubmit(vk_context.graphics_queue, 1, &submit_info, 0)
	vk.QueueWaitIdle(vk_context.graphics_queue)

	vk.FreeCommandBuffers(vk_context.device.vk_device, vk_context.command_pool, 1, &cmd_buf)
}

@(private)
copy_buffer :: proc(src: vk.Buffer, dst: vk.Buffer, size: vk.DeviceSize) {
	cmd_buf := begin_single_time_commands()

	copy_region := vk.BufferCopy {
		size = size,
	}

	vk.CmdCopyBuffer(cmd_buf, src, dst, 1, &copy_region)

	end_single_time_commands(cmd_buf)
}

@(private)
create_uniform_buffers :: proc() {
	size := size_of(UBO)

	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		buffer_info := vk.BufferCreateInfo {
			sType = .BUFFER_CREATE_INFO,
			size  = vk.DeviceSize(size),
			usage = {.UNIFORM_BUFFER},
		}

		alloc_info := vma.AllocationCreateInfo {
			usage = .AUTO,
			flags = {.HOST_ACCESS_SEQUENTIAL_WRITE, .MAPPED},
		}

		vma.CreateBuffer(
			vk_context.allocator,
			buffer_info,
			alloc_info,
			&vk_context.uniform_buffers[i],
			&vk_context.uniform_buffers_allocations[i],
			nil,
		)
	}
	return
}
