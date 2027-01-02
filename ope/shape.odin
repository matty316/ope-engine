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
		} else {
			return {}
		}
	}
}

init_triangle :: proc() -> Shape {
	if backend(.Vulkan) {
		return vk_init_triangle()
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_triangle()
		} else {
			return {}
		}
	}
}

init_quad :: proc() -> Shape {
	if backend(.Vulkan) {
		return vk_init_quad()
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_quad()
		} else {
			return {}
		}
	}
}

init_cube :: proc() -> Shape {
	if backend(.Vulkan) {
		return vk_init_cube()
	} else {
		when ODIN_OS == .Darwin {
			return mtl_init_cube()
		} else {
			return {}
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
	if backend(.Vulkan) {
		tex := texture == nil ? &ope_context.white_texture : texture
		vk_draw_shape(&shape.(VkShape), &tex.(VkTexture), color, pos, angle, rotation, scale)
	} else {
		when ODIN_OS == .Darwin {
			tex := texture == nil ? &ope_context.white_texture : texture
			mtl_draw_shape(
				&shape.(MtlShape),
				&tex.(MtlTexture),
				color,
				pos,
				angle,
				rotation,
				scale,
			)
		}
	}
}

destroy_shape :: proc(shape: ^Shape) {
	if backend(.Vulkan) {
		vk_destroy_shape(&shape.(VkShape))
	} else {
		when ODIN_OS == .Darwin {
			mtl_destroy_shape(&shape.(MtlShape))
		}
	}
}
