#+build darwin
package ope

import ns "core:sys/darwin/Foundation"
import mtl "vendor:darwin/Metal"
import ca "vendor:darwin/QuartzCore"

import sdl "vendor:sdl3"

import "core:fmt"

METAL_SHADER :: #load("../shaders/shader.metal", cstring)

MtlContext :: struct {
	device:                 ^mtl.Device,
	window:                 sdl.MetalView,
	layer:                  ^ca.MetalLayer,
	drawable:               ^ca.MetalDrawable,
	library:                ^mtl.Library,
	cmd_queue:              ^mtl.CommandQueue,
	cmd_buf:                ^mtl.CommandBuffer,
	pipeline:               ^mtl.RenderPipelineState,
	autorelease_pool:       ^ns.AutoreleasePool,
	render_command_encoder: ^mtl.RenderCommandEncoder,
}

mtl_context: MtlContext

init_metal :: proc() {
	mtl_init_device()
	mtl_init_window()
	mtl_create_default_library()
	mtl_create_command_queue()
	mtl_create_render_pipeline()
}

mtl_init_device :: proc() {
	mtl_context.device = mtl.CreateSystemDefaultDevice()
}

mtl_init_window :: proc() {
	mtl_context.window = sdl.Metal_CreateView(ope_context.window)
	mtl_context.layer = (^ca.MetalLayer)(sdl.Metal_GetLayer(mtl_context.window))
	mtl_context.layer->setDevice(mtl_context.device)
	mtl_context.layer->setPixelFormat(.BGRA8Unorm)

	w, h: i32
	sdl.GetWindowSizeInPixels(ope_context.window, &w, &h)
	mtl_context.layer->setDrawableSize(ns.Size{ns.Float(w), ns.Float(h)})
}

mtl_cleanup :: proc() {
	mtl_context.device->release()
}

mtl_create_default_library :: proc() {
	lib_err: ^ns.Error
	mtl_context.library, lib_err = mtl_context.device->newLibraryWithSource(
		ns.AT(METAL_SHADER),
		nil,
	)
	mtl_check(lib_err, "failed to load library")
}

mtl_create_command_queue :: proc() {
	mtl_context.cmd_queue = mtl_context.device->newCommandQueue()
}

mtl_create_render_pipeline :: proc() {
	vertex_func := mtl_context.library->newFunctionWithName(ns.AT("vertexShader"))
	assert(vertex_func != nil)
	fragment_func := mtl_context.library->newFunctionWithName(ns.AT("fragmentShader"))
	assert(fragment_func != nil)

	render_pipeline_desc := mtl.RenderPipelineDescriptor.alloc()->init()
	render_pipeline_desc->setLabel(ns.AT("Ope Pipeline"))
	render_pipeline_desc->setVertexFunction(vertex_func)
	render_pipeline_desc->setFragmentFunction(fragment_func)
	assert(render_pipeline_desc != nil)
	pixel_format := mtl_context.layer->pixelFormat()
	render_pipeline_desc->colorAttachments()->object(0)->setPixelFormat(pixel_format)

	vertex_desc := mtl.VertexDescriptor.vertexDescriptor()

	attr0 := vertex_desc->attributes()->object(0)
	attr0->setFormat(.Float3)
	attr0->setOffset(ns.UInteger(offset_of(Vertex, pos)))
	attr0->setBufferIndex(0)

	attr1 := vertex_desc->attributes()->object(1)
	attr1->setFormat(.Float3)
	attr1->setOffset(ns.UInteger(offset_of(Vertex, norm)))
	attr1->setBufferIndex(0)

	attr2 := vertex_desc->attributes()->object(2)
	attr2->setFormat(.Float2)
	attr2->setOffset(ns.UInteger(offset_of(Vertex, uv)))
	attr2->setBufferIndex(0)

	layout0 := vertex_desc->layouts()->object(0)
	layout0->setStride(size_of(Vertex))
	layout0->setStepFunction(.PerVertex)

	render_pipeline_desc->setVertexDescriptor(vertex_desc)

	pipeline_err: ^ns.Error
	mtl_context.pipeline, pipeline_err = mtl_context.device->newRenderPipelineStateWithDescriptor(
		render_pipeline_desc,
	)
	mtl_check(pipeline_err, "unable to create pipeline")
	render_pipeline_desc->release()
}

mtl_begin_drawing :: proc() {
	mtl_context.autorelease_pool = ns.AutoreleasePool.alloc()->init()
	mtl_context.drawable = mtl_context.layer->nextDrawable()

	mtl_context.cmd_buf = mtl_context.cmd_queue->commandBuffer()

	renderpass_desc := mtl.RenderPassDescriptor.alloc()->init()
	cd := renderpass_desc->colorAttachments()->object(0)
	cd->setTexture(mtl_context.drawable->texture())
	cd->setLoadAction(.Clear)
	cd->setClearColor(mtl.ClearColor{41.0 / 255.0, 42.0 / 255.0, 48.0 / 255.0, 1.0})
	cd->setStoreAction(.Store)

	mtl_context.render_command_encoder = mtl_context.cmd_buf->renderCommandEncoderWithDescriptor(
		renderpass_desc,
	)
	renderpass_desc->release()

	mtl_context.render_command_encoder->setRenderPipelineState(mtl_context.pipeline)
}

mtl_end_drawing :: proc() {
	mtl_context.render_command_encoder->endEncoding()

	mtl_context.cmd_buf->presentDrawable(mtl_context.drawable)
	mtl_context.cmd_buf->commit()
	mtl_context.cmd_buf->waitUntilCompleted()

	mtl_context.autorelease_pool->release()
}


mtl_check :: proc(err: ^ns.Error, message: string) {
	if err != nil {
		fmt.eprintfln("%s\n%s", message, err->localizedDescription())
	}
}
