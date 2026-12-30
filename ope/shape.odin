package ope

import vma "../lib/vma"
import vk "vendor:vulkan"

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
