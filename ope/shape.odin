package ope

import vma "../lib/vma"
import vk "vendor:vulkan"

Shape :: struct {
	vertex_buffer: vk.Buffer,
	index_buffer:  vk.Buffer,
	index_count:   u32,
}


init_triangle :: proc() -> Shape {
	triangle: Shape
	triangle.vertex_buffer = create_vertex_buffer(TRIANGLE_VERTICES)
	triangle.index_count = 3
	return triangle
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
	vk.CmdDraw(vk_context.command_buffers[vk_context.frame_index], shape.index_count, 1, 0, 0)
}

destroy_shape :: proc(shape: ^Shape) {
	vk.DeviceWaitIdle(vk_context.device.vk_device)
	vk.DestroyBuffer(vk_context.device.vk_device, shape.vertex_buffer, nil)
}
