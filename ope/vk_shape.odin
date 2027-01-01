package ope

import vk "vendor:vulkan"

import "core:math/linalg"

@(private)
VkShape :: struct {
	vertex_buffer:    vk.Buffer,
	index_buffer:     vk.Buffer,
	has_index_buffer: bool,
	index_count:      u32,
}

@(private)
vk_init_triangle :: proc() -> (triangle: VkShape) {
	triangle.vertex_buffer = create_vertex_buffer(TRIANGLE_VERTICES)
	triangle.has_index_buffer = false
	triangle.index_count = 3
	return
}

@(private)
vk_init_quad :: proc() -> (quad: VkShape) {
	quad.vertex_buffer = create_vertex_buffer(QUAD_VERTICES)
	quad.index_buffer = create_index_buffer(QUAD_INDICES)
	quad.has_index_buffer = true
	quad.index_count = 6
	return
}

@(private)
vk_init_cube :: proc() -> (cube: VkShape) {
	cube.vertex_buffer = create_vertex_buffer(CUBE_VERTICES)
	cube.index_buffer = create_index_buffer(CUBE_INDICES)
	cube.has_index_buffer = true
	cube.index_count = 36
	return
}

@(private)
vk_draw_shape :: proc(
	shape: ^VkShape,
	texture: ^VkTexture,
	pos: [3]f32 = {0, 0, 0},
	angle: f32 = 0,
	rotation: [3]f32 = {1, 1, 1},
	scale: [3]f32 = {1, 1, 1},
) {
	buffers: []vk.Buffer = {shape.vertex_buffer}
	offsets: []vk.DeviceSize = {0}
	vk.CmdBindVertexBuffers(
		vk_context.command_buffers[vk_context.frame_index],
		0,
		1,
		&buffers[0],
		&offsets[0],
	)
	if shape.has_index_buffer {
		vk.CmdBindIndexBuffer(
			vk_context.command_buffers[vk_context.frame_index],
			shape.index_buffer,
			0,
			.UINT16,
		)
	}

	model := linalg.MATRIX4F32_IDENTITY
	model *= linalg.matrix4_translate_f32(pos)
	model *= linalg.matrix4_rotate_f32(f32(linalg.to_radians(angle)), rotation)
	model *= linalg.matrix4_scale_f32(scale)

	push_constants := PushConstants {
		model = model,
	}

	vk.CmdPushConstants(
		vk_context.command_buffers[vk_context.frame_index],
		vk_context.pipeline_layout,
		{.VERTEX},
		0,
		size_of(push_constants),
		&push_constants,
	)

	vk.CmdBindDescriptorSets(
		command_buffer(),
		.GRAPHICS,
		vk_context.pipeline_layout,
		1,
		1,
		&texture.descriptor_set,
		0,
		nil,
	)


	if shape.has_index_buffer {
		vk.CmdDrawIndexed(
			vk_context.command_buffers[vk_context.frame_index],
			shape.index_count,
			1,
			0,
			0,
			0,
		)
	} else {
		vk.CmdDraw(vk_context.command_buffers[vk_context.frame_index], shape.index_count, 1, 0, 0)
	}
}

@(private)
vk_destroy_shape :: proc(shape: ^VkShape) {
	vk.DeviceWaitIdle(vk_context.device.vk_device)
	vk.DestroyBuffer(vk_context.device.vk_device, shape.vertex_buffer, nil)
	if shape.has_index_buffer {vk.DestroyBuffer(vk_context.device.vk_device, shape.index_buffer, nil)}
}
