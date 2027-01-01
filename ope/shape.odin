package ope

when ODIN_OS == .Darwin {
	Shape :: union {
		VkShape,
		MtlShape,
	}
} else {
	Shape :: union {
		VkShape,
	}
}

init_shape :: proc(vertices: []Vertex, indices: []u16) -> Shape {
	if ope_context.backend == .Vulkan {
		return vk_init_shape(vertices, indices)
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_shape(vertices, indices)
		}
	}
}

init_triangle :: proc() -> Shape {
	if backend(.Vulkan) {
		return vk_init_triangle()
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_triangle()
		}
	}
}

init_quad :: proc() -> Shape {
	if backend(.Vulkan) {
		return vk_init_quad()
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_quad()
		}
	}
}

init_cube :: proc() -> Shape {
	if backend(.Vulkan) {
		return vk_init_cube()
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_cube()
		}
	}
}

draw_floor :: proc(texture: ^Texture) {
	draw_shape(
		&ope_context.floor,
		texture,
		pos = {0, -0.5, 0},
		rotation = {1, 0, 0},
		angle = -90,
		scale = 100,
	)
}

draw_shape :: proc(
	shape: ^Shape,
	texture: ^Texture = nil,
	color: [4]f32 = {1, 1, 1, 1},
	pos: [3]f32 = {0, 0, 0},
	angle: f32 = 0,
	rotation: [3]f32 = {1, 1, 1},
	scale: [3]f32 = {1, 1, 1},
) {
	switch &s in shape {
	case VkShape:
		tex := texture == nil ? &ope_context.white_texture : texture
		vk_draw_shape(&s, &tex.(VkTexture), color, pos, angle, rotation, scale)
	case MtlShape:
		when ODIN_OS == .Darwin {
			mtl_draw_shape(&s)
		}
	}
}

destroy_shape :: proc(shape: ^Shape) {
	switch &s in shape {
	case VkShape:
		vk_destroy_shape(&s)
	case MtlShape:
		when ODIN_OS == .Darwin {
			mtl_destroy_shape(&s)
		}
	}
}
