package ope

import vma "../lib/vma"
import sdl "vendor:sdl3"
import vk "vendor:vulkan"

import "core:math/linalg"

Shape :: struct {
	vertex_buffer:    vk.Buffer,
	index_buffer:     vk.Buffer,
	has_index_buffer: bool,
	index_count:      u32,
}


init_triangle :: proc() -> (triangle: Shape) {
	triangle.vertex_buffer = create_vertex_buffer(TRIANGLE_VERTICES)
	triangle.has_index_buffer = false
	triangle.index_count = 3
	return
}

init_quad :: proc() -> (quad: Shape) {
	quad.vertex_buffer = create_vertex_buffer(QUAD_VERTICES)
	quad.index_buffer = create_index_buffer(QUAD_INDICES)
	quad.has_index_buffer = true
	quad.index_count = 6
	return
}

draw_shape :: proc(shape: ^Shape) {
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
	model *= linalg.matrix4_rotate_f32(f32(linalg.to_radians(55.0)), {1, 0, 0})

	view := linalg.matrix4_translate_f32({0, 0, -3})

	w, h: i32
	sdl.GetWindowSizeInPixels(vk_context.window, &w, &h)
	proj := linalg.matrix4_perspective_f32(f32(linalg.to_radians(45.0)), f32(w) / f32(h), 0.1, 100)

	push_constants := PushConstants {
		model = model,
		vp    = proj * view,
	}

	vk.CmdPushConstants(
		vk_context.command_buffers[vk_context.frame_index],
		vk_context.pipeline_layout,
		{.VERTEX},
		0,
		size_of(push_constants),
		&push_constants,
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

destroy_shape :: proc(shape: ^Shape) {
	vk.DeviceWaitIdle(vk_context.device.vk_device)
	vk.DestroyBuffer(vk_context.device.vk_device, shape.vertex_buffer, nil)
	if shape.has_index_buffer {vk.DestroyBuffer(vk_context.device.vk_device, shape.index_buffer, nil)}
}
