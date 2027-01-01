package ope

import vk "vendor:vulkan"

@(private)
PushConstants :: struct {
	model: matrix[4, 4]f32,
	color: [4]f32,
}

@(private)
get_binding_description :: proc() -> vk.VertexInputBindingDescription {
	return {binding = 0, stride = size_of(Vertex), inputRate = .VERTEX}
}

@(private)
get_attr_descriptions :: proc() -> [3]vk.VertexInputAttributeDescription {
	return [3]vk.VertexInputAttributeDescription {
		{
			binding = 0,
			location = 0,
			format = .R32G32B32_SFLOAT,
			offset = u32(offset_of(Vertex, pos)),
		},
		{
			binding = 0,
			location = 1,
			format = .R32G32B32_SFLOAT,
			offset = u32(offset_of(Vertex, norm)),
		},
		{binding = 0, location = 2, format = .R32G32_SFLOAT, offset = u32(offset_of(Vertex, uv))},
	}
}
