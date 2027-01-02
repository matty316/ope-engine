package ope

import "core:fmt"
import "core:os"

import vkb "../lib/vkb"
import vma "../lib/vma"
import vk "vendor:vulkan"

@(private)
MAX_FRAMES_IN_FLIGHT :: 2

@(private)
VkContext :: struct {
	instance:                    vkb.Instance,
	physical_device:             vkb.Physical_Device,
	device:                      vkb.Device,
	surface:                     vk.SurfaceKHR,
	debug_messenger:             vk.DebugUtilsMessengerEXT,
	swapchain:                   vkb.Swapchain,
	swapchain_images:            []vk.Image,
	swapchain_image_views:       []vk.ImageView,
	graphics_queue:              vk.Queue,
	present_queue:               vk.Queue,
	pipeline_layout:             vk.PipelineLayout,
	graphics_pipeline:           vk.Pipeline,
	command_pool:                vk.CommandPool,
	command_buffers:             [MAX_FRAMES_IN_FLIGHT]vk.CommandBuffer,
	present_semaphores:          [MAX_FRAMES_IN_FLIGHT]vk.Semaphore,
	render_semaphores:           [dynamic]vk.Semaphore,
	draw_fences:                 [MAX_FRAMES_IN_FLIGHT]vk.Fence,
	frame_index:                 u32,
	frambuffer_resized:          bool,
	allocator:                   vma.Allocator,
	ubo_set_layout:              vk.DescriptorSetLayout,
	texture_set_layout:          vk.DescriptorSetLayout,
	descriptor_pool:             vk.DescriptorPool,
	descriptor_sets:             [MAX_FRAMES_IN_FLIGHT]vk.DescriptorSet,
	uniform_buffers:             [MAX_FRAMES_IN_FLIGHT]vk.Buffer,
	uniform_buffers_allocations: [MAX_FRAMES_IN_FLIGHT]vma.Allocation,
	depth_image:                 vk.Image,
	depth_image_alloc:           vma.Allocation,
	depth_image_view:            vk.ImageView,
	msaa_samples:                vk.SampleCountFlag,
	color_image:                 vk.Image,
	color_image_alloc:           vma.Allocation,
	color_image_view:            vk.ImageView,
}

@(private)
vk_context: VkContext

@(private)
init_vulkan :: proc() {
	init_device()
	get_queues()
	create_swapchain()
	create_image_views()
	create_descriptor_set_layout()
	create_graphics_pipeline()
	create_command_pool()
	create_descriptor_pool()
	create_color_resources()
	create_depth_resources()
	create_uniform_buffers()
	create_uniform_descriptor_sets()
	create_command_buffer()
	create_sync_objects()
}

@(private)
vk_cleanup :: proc() {
	vk.DeviceWaitIdle(vk_context.device.vk_device)

	vk.DestroyImageView(device(), vk_context.color_image_view, nil)
	vma.DestroyImage(vk_context.allocator, vk_context.color_image, vk_context.color_image_alloc)
	vk.DestroyImageView(device(), vk_context.depth_image_view, nil)
	vma.DestroyImage(vk_context.allocator, vk_context.depth_image, vk_context.depth_image_alloc)

	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		vk.DestroyBuffer(device(), vk_context.uniform_buffers[i], nil)
	}

	vk.DestroyDescriptorPool(device(), vk_context.descriptor_pool, nil)
	vk.DestroyDescriptorSetLayout(device(), vk_context.ubo_set_layout, nil)
	vk.DestroyDescriptorSetLayout(device(), vk_context.texture_set_layout, nil)

	vma.DestroyAllocator(vk_context.allocator)

	for i in 0 ..< len(vk_context.swapchain_images) {
		vk.DestroySemaphore(vk_context.device.vk_device, vk_context.render_semaphores[i], nil)
	}

	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		vk.DestroySemaphore(vk_context.device.vk_device, vk_context.present_semaphores[i], nil)
		vk.DestroyFence(vk_context.device.vk_device, vk_context.draw_fences[i], nil)
	}
	vk.DestroyCommandPool(vk_context.device.vk_device, vk_context.command_pool, nil)
	vk.DestroyPipeline(vk_context.device.vk_device, vk_context.graphics_pipeline, nil)
	vk.DestroyPipelineLayout(vk_context.device.vk_device, vk_context.pipeline_layout, nil)
	destroy_swapchain()
	vk.DestroySurfaceKHR(vk_context.instance.vk_instance, vk_context.surface, nil)
	vkb.destroy_physical_device(&vk_context.physical_device)
	vkb.destroy_device(&vk_context.device)
	vkb.destroy_instance(&vk_context.instance)
}

@(private)
vk_check :: proc(result: vk.Result, message: string) {
	if result != .SUCCESS {
		fmt.eprintln(message)
		os.exit(1)
	}
}

@(private)
check :: proc(err: vkb.Error, message: string) {
	if err != nil {
		fmt.eprintfln("%s: %#v", message, err)
		os.exit(1)
	}
}

@(private)
device :: proc() -> vk.Device {
	return vk_context.device.vk_device
}

@(private)
command_buffer :: proc() -> vk.CommandBuffer {
	return vk_context.command_buffers[vk_context.frame_index]
}
