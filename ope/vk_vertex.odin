package ope

import vma "../lib/vma"
import vk "vendor:vulkan"

Vertex :: struct {
	pos:   [2]f32,
	color: [3]f32,
}

//odinfmt: disable
TRIANGLE_VERTICES: []Vertex : {
	{{ 0.0, -0.5}, {1, 0, 0}},
	{{ 0.5,  0.5}, {0, 1, 0}},
	{{-0.5,  0.5}, {0, 0, 1}},
}

QUAD_VERTICES: []Vertex : {
	{{-0.5, -0.5}, {1.0, 0.0, 0.0}},
  {{0.5, -0.5}, {0.0, 1.0, 0.0}},
  {{0.5, 0.5}, {0.0, 0.0, 1.0}},
  {{-0.5, 0.5}, {1.0, 1.0, 1.0}}
}

QUAD_INDICES: []u16 : {
	 0, 1, 2, 2, 3, 0
}
//odinfmt:enable

@(private)
get_binding_description :: proc() -> vk.VertexInputBindingDescription {
	return {binding = 0, stride = size_of(Vertex), inputRate = .VERTEX}
}

@(private)
get_attr_descriptions :: proc() -> [2]vk.VertexInputAttributeDescription {
	return [2]vk.VertexInputAttributeDescription {
		{location = 0, binding = 0, format = .R32G32_SFLOAT, offset = u32(offset_of(Vertex, pos))},
		{
			location = 1,
			binding = 0,
			format = .R32G32B32_SFLOAT,
			offset = u32(offset_of(Vertex, color)),
		},
	}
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
