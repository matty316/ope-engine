package ope

import "core:fmt"
import "core:image"
import "core:os"

import vma "../lib/vma"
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
	image: vk.Image,
	old_layout: vk.ImageLayout,
	new_layout: vk.ImageLayout,
	src_access_mask: vk.AccessFlags2,
	dst_access_mask: vk.AccessFlags2,
	src_stage_mask: vk.PipelineStageFlags2,
	dst_stage_mask: vk.PipelineStageFlags2,
	image_aspect_flags: vk.ImageAspectFlags,
	mip_levels: u32,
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
		image = image,
		subresourceRange = {
			aspectMask = image_aspect_flags,
			baseMipLevel = 0,
			levelCount = mip_levels,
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

@(private)
create_image :: proc(
	w, h, mip_levels: u32,
	num_samples: vk.SampleCountFlags,
	format: vk.Format,
	tiling: vk.ImageTiling,
	usage: vk.ImageUsageFlags,
	image: ^vk.Image,
	image_alloc: ^vma.Allocation,
) {
	img_create_info := vk.ImageCreateInfo {
		sType = .IMAGE_CREATE_INFO,
		imageType = .D2,
		extent = {width = u32(w), height = u32(h), depth = 1},
		mipLevels = mip_levels,
		arrayLayers = 1,
		format = format,
		tiling = tiling,
		initialLayout = .UNDEFINED,
		usage = usage,
		sharingMode = .EXCLUSIVE,
		samples = num_samples,
	}

	img_alloc_create_info := vma.AllocationCreateInfo {
		usage    = .AUTO,
		flags    = {.DEDICATED_MEMORY},
		priority = 1,
	}

	vk_check(
		vma.CreateImage(
			vk_context.allocator,
			img_create_info,
			img_alloc_create_info,
			image,
			image_alloc,
			nil,
		),
		"unable to create image",
	)
}

@(private)
find_supported_format :: proc(
	candidates: []vk.Format,
	tiling: vk.ImageTiling,
	features: vk.FormatFeatureFlags,
) -> vk.Format {
	for format in candidates {
		props: vk.FormatProperties
		vk.GetPhysicalDeviceFormatProperties(
			vk_context.physical_device.vk_physical_device,
			format,
			&props,
		)

		if tiling == .LINEAR && props.linearTilingFeatures & features == features {
			return format
		} else if tiling == .OPTIMAL && props.optimalTilingFeatures & features == features {
			return format
		}
	}

	fmt.eprintln("failed to find supported forma")
	os.exit(1)
}

@(private)
create_image_view :: proc(
	img: vk.Image,
	format: vk.Format,
	aspect_flags: vk.ImageAspectFlags,
	mip_levels: u32,
) -> (
	image_view: vk.ImageView,
) {
	view_info := vk.ImageViewCreateInfo {
		sType = .IMAGE_VIEW_CREATE_INFO,
		image = img,
		viewType = .D2,
		format = format,
		subresourceRange = {
			aspectMask = aspect_flags,
			baseMipLevel = 0,
			levelCount = mip_levels,
			baseArrayLayer = 0,
			layerCount = 1,
		},
	}


	vk_check(
		vk.CreateImageView(device(), &view_info, nil, &image_view),
		"failed to create texture image view",
	)
	return
}

@(private)
transition_image :: proc(
	img: vk.Image,
	format: vk.Format,
	old_layout: vk.ImageLayout,
	new_layout: vk.ImageLayout,
	mip_levels: u32,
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
			levelCount = mip_levels,
			baseArrayLayer = 0,
			layerCount = 1,
		},
	}

	src_stage: vk.PipelineStageFlags
	dst_stage: vk.PipelineStageFlags

	if old_layout == .UNDEFINED && new_layout == .TRANSFER_DST_OPTIMAL {
		barrier.srcAccessMask = {}
		barrier.dstAccessMask = {.TRANSFER_WRITE}
		src_stage = {.TOP_OF_PIPE}
		dst_stage = {.TRANSFER}
	} else if old_layout == .TRANSFER_DST_OPTIMAL && new_layout == .SHADER_READ_ONLY_OPTIMAL {
		barrier.srcAccessMask = {.TRANSFER_WRITE}
		barrier.dstAccessMask = {.SHADER_READ}
		src_stage = {.TRANSFER}
		dst_stage = {.FRAGMENT_SHADER}
	}

	vk.CmdPipelineBarrier(cmd_buf, src_stage, dst_stage, {}, 0, nil, 0, nil, 1, &barrier)

	end_single_time_commands(cmd_buf)
}
