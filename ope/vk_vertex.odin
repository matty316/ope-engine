package ope

import vk "vendor:vulkan"

Vertex :: struct {
	pos:   [2]f32,
	color: [3]f32,
}

PushConstants :: struct {
	model: matrix[4, 4]f32,
	vp:    matrix[4, 4]f32,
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
