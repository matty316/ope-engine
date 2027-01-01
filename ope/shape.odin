package ope

Shape :: union {
	VkShape,
}

init_shape :: proc(vertices: []Vertex, indices: []u16) -> Shape {
	return vk_init_shape(vertices, indices)
}

init_triangle :: proc() -> Shape {
	return vk_init_triangle()
}

init_quad :: proc() -> Shape {
	return vk_init_quad()
}

init_cube :: proc() -> Shape {
	return vk_init_cube()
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
	}
}

destroy_shape :: proc(shape: ^Shape) {
	switch &s in shape {
	case VkShape:
		vk_destroy_shape(&s)
	}
}
