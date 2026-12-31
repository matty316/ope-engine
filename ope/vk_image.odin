package ope

import "core:fmt"
import "core:mem"
import "core:os"

import vma "../lib/vma"
import stbi "vendor:stb/image"
import vk "vendor:vulkan"

@(private)
create_image_views :: proc() {
	assert(len(vk_context.swapchain_images) != 0)

	create_info := vk.ImageViewCreateInfo {
		sType = .IMAGE_VIEW_CREATE_INFO,
		viewType = .D2,
		format = vk_context.swapchain.vk_image_format,
		subresourceRange = {aspectMask = {.COLOR}, levelCount = 1, layerCount = 1},
	}

	image_views: [dynamic]vk.ImageView
	for image in vk_context.swapchain_images {
		create_info.image = image
		image_view: vk.ImageView
		vk_check(
			vk.CreateImageView(vk_context.device.vk_device, &create_info, nil, &image_view),
			"unable to create image view",
		)
		append(&image_views, image_view)
	}
	vk_context.swapchain_image_views = image_views[:]
}

@(private)
transition_image_layout :: proc(
	image_index: u32,
	old_layout: vk.ImageLayout,
	new_layout: vk.ImageLayout,
	src_access_mask: vk.AccessFlags2,
	dst_access_mask: vk.AccessFlags2,
	src_stage_mask: vk.PipelineStageFlags2,
	dst_stage_mask: vk.PipelineStageFlags2,
) {
	barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		srcStageMask = src_stage_mask,
		srcAccessMask = src_access_mask,
		dstStageMask = dst_stage_mask,
		dstAccessMask = dst_access_mask,
		oldLayout = old_layout,
		newLayout = new_layout,
		srcQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		dstQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		image = vk_context.swapchain_images[image_index],
		subresourceRange = {
			aspectMask = {.COLOR},
			baseMipLevel = 0,
			levelCount = 1,
			baseArrayLayer = 0,
			layerCount = 1,
		},
	}

	dependency_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		dependencyFlags         = {},
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &barrier,
	}

	vk.CmdPipelineBarrier2(vk_context.command_buffers[vk_context.frame_index], &dependency_info)
}

create_texture_image :: proc() {
	w, h, channels: i32
	pixels := stbi.load("../textures/statue.jpg", &w, &h, &channels, 4)
	size := w * h * 4
	if pixels == nil {
		fmt.eprintfln("unable to load image")
		os.exit(1)
	}

	staging_buffer_info := vk.BufferCreateInfo {
		sType = .BUFFER_CREATE_INFO,
		usage = {.TRANSFER_SRC},
		size  = vk.DeviceSize(size),
	}

	alloc_create_info := vma.AllocationCreateInfo {
		usage = .AUTO,
		flags = {.HOST_ACCESS_SEQUENTIAL_WRITE, .MAPPED},
	}

	staging_buffer: vk.Buffer
	alloc: vma.Allocation
	alloc_info: vma.AllocationInfo
	vma.CreateBuffer(
		vk_context.allocator,
		staging_buffer_info,
		alloc_create_info,
		&staging_buffer,
		&alloc,
		&alloc_info,
	)

	mem.copy(alloc_info.pMappedData, pixels, int(size))
	stbi.image_free(pixels)

	img_create_info := vk.ImageCreateInfo {
		sType = .IMAGE_CREATE_INFO,
		imageType = .D2,
		extent = {width = u32(w), height = u32(h), depth = 1},
		mipLevels = 1,
		arrayLayers = 1,
		format = .R8G8B8A8_SRGB,
		tiling = .OPTIMAL,
		initialLayout = .UNDEFINED,
		usage = {.TRANSFER_DST, .SAMPLED},
		sharingMode = .EXCLUSIVE,
		samples = {._1},
	}

	img_alloc_create_info := vma.AllocationCreateInfo {
		usage    = .AUTO,
		flags    = {.DEDICATED_MEMORY},
		priority = 1,
	}

	img: vk.Image
	img_alloc: vma.Allocation
	vma.CreateImage(
		vk_context.allocator,
		img_create_info,
		img_alloc_create_info,
		&vk_context.texture_image,
		&img_alloc,
		nil,
	)
}

transition_image :: proc(
	img: vk.Image,
	format: vk.Format,
	old_layout: vk.ImageLayout,
	new_layout: vk.ImageLayout,
) {
	cmd_buf := begin_single_time_commands()

	barrier := vk.ImageMemoryBarrier {
		sType = .IMAGE_MEMORY_BARRIER,
		oldLayout = old_layout,
		newLayout = new_layout,
		srcQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		dstQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		image = img,
		subresourceRange = {
			aspectMask = {.COLOR},
			baseMipLevel = 0,
			levelCount = 1,
			baseArrayLayer = 0,
			layerCount = 1,
		},
		srcAccessMask = {},
		dstAccessMask = {},
	}

	vk.CmdPipelineBarrier(cmd_buf, {}, {}, {}, 0, nil, 0, nil, 1, &barrier)

	end_single_time_commands(cmd_buf)
}

copy_buffer_to_image :: proc() {

}
