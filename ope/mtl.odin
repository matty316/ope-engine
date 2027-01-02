#+build darwin
package ope

import "core:fmt"
import "core:math/linalg"

import cg "core:sys/darwin/CoreGraphics"
import ns "core:sys/darwin/Foundation"
import mtl "vendor:darwin/Metal"
import ca "vendor:darwin/QuartzCore"
import sdl "vendor:sdl3"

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
	matrices:               Matrices,
	depth_stencil_state:    ^mtl.DepthStencilState,
	msaaRenderTexture:      ^mtl.Texture,
	depth_texture:          ^mtl.Texture,
	sample_count:           i32,
	renderpass_desc:        ^mtl.RenderPassDescriptor,
}

mtl_context: MtlContext

Matrices :: struct {
	model: matrix[4, 4]f32,
	vp:    matrix[4, 4]f32,
}

init_metal :: proc() {
	mtl_context.sample_count = 4
	mtl_init_device()
	mtl_init_window()
	mtl_create_default_library()
	mtl_create_command_queue()
	mtl_create_render_pipeline()
	mtl_create_depth_and_msaa_textures()
	mtl_create_renderpass_desc()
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
	defer vertex_func->release()
	assert(vertex_func != nil)
	fragment_func := mtl_context.library->newFunctionWithName(ns.AT("fragmentShader"))
	defer fragment_func->release()
	assert(fragment_func != nil)

	render_pipeline_desc := mtl.RenderPipelineDescriptor.alloc()->init()
	defer render_pipeline_desc->release()
	render_pipeline_desc->setLabel(ns.AT("Ope Pipeline"))
	render_pipeline_desc->setVertexFunction(vertex_func)
	render_pipeline_desc->setFragmentFunction(fragment_func)
	render_pipeline_desc->setSampleCount(ns.UInteger(mtl_context.sample_count))
	render_pipeline_desc->setDepthAttachmentPixelFormat(.Depth32Float)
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

	depth_stencil_desc := mtl.DepthStencilDescriptor.alloc()->init()
	depth_stencil_desc->setDepthCompareFunction(.LessEqual)
	depth_stencil_desc->setDepthWriteEnabled(true)
	mtl_context.depth_stencil_state = mtl_context.device->newDepthStencilStateWithDescriptor(
		depth_stencil_desc,
	)
}

mtl_begin_drawing :: proc() {
	mtl_context.autorelease_pool = ns.AutoreleasePool.alloc()->init()
	mtl_context.drawable = mtl_context.layer->nextDrawable()

	mtl_context.cmd_buf = mtl_context.cmd_queue->commandBuffer()

	mtl_update_renderpass_desc()
	mtl_context.render_command_encoder = mtl_context.cmd_buf->renderCommandEncoderWithDescriptor(
		mtl_context.renderpass_desc,
	)

	mtl_context.render_command_encoder->setFrontFacingWinding(.CounterClockwise)
	mtl_context.render_command_encoder->setCullMode(.Back)
	mtl_context.render_command_encoder->setRenderPipelineState(mtl_context.pipeline)
	mtl_context.render_command_encoder->setDepthStencilState(mtl_context.depth_stencil_state)

	w, h: i32
	sdl.GetWindowSizeInPixels(window(), &w, &h)
	fov: f32 = f32(linalg.to_radians(45.0))
	proj := linalg.matrix4_perspective_f32(fov, f32(w) / f32(h), 0.1, 100)

	view := get_view(&ope_context.camera)
	mtl_context.matrices.vp = proj * view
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

mtl_create_depth_and_msaa_textures :: proc() {
	msaa_desc := mtl.TextureDescriptor.alloc()->init()
	defer msaa_desc->release()
	msaa_desc->setTextureType(._2DMultisample)
	msaa_desc->setPixelFormat(.BGRA8Unorm)
	msaa_desc->setWidth(ns.UInteger(mtl_context.layer->drawableSize().width))
	msaa_desc->setHeight(ns.UInteger(mtl_context.layer->drawableSize().height))
	msaa_desc->setSampleCount(ns.UInteger(mtl_context.sample_count))
	msaa_desc->setUsage({.RenderTarget})

	mtl_context.msaaRenderTexture = mtl_context.device->newTextureWithDescriptor(msaa_desc)

	depth_desc := mtl.TextureDescriptor.alloc()->init()
	defer depth_desc->release()
	depth_desc->setTextureType(._2DMultisample)
	depth_desc->setPixelFormat(.Depth32Float)
	depth_desc->setWidth(ns.UInteger(mtl_context.layer->drawableSize().width))
	depth_desc->setHeight(ns.UInteger(mtl_context.layer->drawableSize().height))
	depth_desc->setUsage({.RenderTarget})
	depth_desc->setSampleCount(ns.UInteger(mtl_context.sample_count))

	mtl_context.depth_texture = mtl_context.device->newTextureWithDescriptor(depth_desc)
}

mtl_resize_frame_buffer :: proc(w, h: i32) {
	mtl_context.layer->setDrawableSize(cg.Size{f64(w), f64(h)})
	if mtl_context.msaaRenderTexture != nil {
		mtl_context.msaaRenderTexture->release()
		mtl_context.msaaRenderTexture = nil
	}
	if mtl_context.depth_texture != nil {
		mtl_context.depth_texture->release()
		mtl_context.depth_texture = nil
	}
	mtl_create_depth_and_msaa_textures()
	mtl_context.drawable = mtl_context.layer->nextDrawable()
	mtl_update_renderpass_desc()
}

mtl_update_renderpass_desc :: proc() {
	mtl_context.renderpass_desc->colorAttachments()->object(0)->setTexture(
		mtl_context.msaaRenderTexture,
	)
	mtl_context.renderpass_desc->colorAttachments()->object(0)->setResolveTexture(
		mtl_context.drawable->texture(),
	)
	mtl_context.renderpass_desc->depthAttachment()->setTexture(mtl_context.depth_texture)
}

mtl_create_renderpass_desc :: proc() {
	mtl_context.renderpass_desc = mtl.RenderPassDescriptor.alloc()->init()
	color_attachment := mtl_context.renderpass_desc->colorAttachments()->object(0)
	depth_attachment := mtl_context.renderpass_desc->depthAttachment()

	color_attachment->setTexture(mtl_context.drawable->texture())
	color_attachment->setLoadAction(.Clear)
	color_attachment->setClearColor(mtl.ClearColor{41.0 / 255.0, 42.0 / 255.0, 48.0 / 255.0, 1.0})
	color_attachment->setStoreAction(.MultisampleResolve)

	depth_attachment->setTexture(mtl_context.depth_texture)
	depth_attachment->setLoadAction(.Clear)
	depth_attachment->setStoreAction(.DontCare)
	depth_attachment->setClearDepth(1.0)
}
