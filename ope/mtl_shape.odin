#+build darwin
package ope

import "core:math/linalg"

import ns "core:sys/darwin/Foundation"
import mtl "vendor:darwin/Metal"

MtlShape :: struct {
	vertex_buffer:    ^mtl.Buffer,
	index_buffer:     ^mtl.Buffer,
	index_count:      u32,
	has_index_buffer: bool,
}

mtl_init_shape :: proc(vertices: []Vertex, indices: []u16 = {}) -> (shape: MtlShape) {
	shape.vertex_buffer = mtl_context.device->newBufferWithSlice(vertices, {.StorageModeManaged})
	if len(indices) > 0 {
		shape.index_buffer = mtl_context.device->newBufferWithSlice(indices, {.StorageModeManaged})
		shape.has_index_buffer = true
		shape.index_count = u32(len(indices))
	} else {
		shape.has_index_buffer = false
		shape.index_count = u32(len(vertices))
	}
	return
}

mtl_init_triangle :: proc() -> MtlShape {
	return mtl_init_shape(TRIANGLE_VERTICES)
}

mtl_init_quad :: proc() -> MtlShape {
	return mtl_init_shape(QUAD_VERTICES, QUAD_INDICES)
}

mtl_init_cube :: proc() -> MtlShape {
	return mtl_init_shape(CUBE_VERTICES, CUBE_INDICES)
}

mtl_draw_shape :: proc(
	shape: ^MtlShape,
	texture: ^MtlTexture,
	color: [4]f32,
	pos: [3]f32,
	angle: f32,
	rotation: [3]f32,
	scale: [3]f32,
) {
	model := linalg.MATRIX4F32_IDENTITY
	model *= linalg.matrix4_translate_f32(pos)
	model *= linalg.matrix4_rotate_f32(f32(linalg.to_radians(angle)), rotation)
	model *= linalg.matrix4_scale_f32(scale)
	mtl_context.matrices.model = model
	mtl_context.render_command_encoder->setVertexBytes(
		&mtl_context.matrices,
		size_of(Matrices),
		11,
	)

	mtl_context.render_command_encoder->setVertexBuffer(shape.vertex_buffer, 0, 0)
	mtl_context.render_command_encoder->setFragmentTexture(texture.texture, 0)
	if shape.has_index_buffer {
		mtl_context.render_command_encoder->drawIndexedPrimitives(
			.Triangle,
			ns.UInteger(shape.index_count),
			.UInt16,
			shape.index_buffer,
			0,
		)
	} else {
		mtl_context.render_command_encoder->drawPrimitives(
			.Triangle,
			0,
			ns.UInteger(shape.index_count),
		)
	}
}

mtl_destroy_shape :: proc(shape: ^MtlShape) {
	shape.vertex_buffer->release()
	if shape.has_index_buffer {
		shape.index_buffer->release()
	}
}
