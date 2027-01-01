package ope

import "core:fmt"
import "core:mem"
import "core:os"

import vma "../lib/vma"
import stbi "vendor:stb/image"
import vk "vendor:vulkan"

MAX_TEXTURES :: 100

VkTexture :: struct {
	texture_image:       vk.Image,
	texture_image_alloc: vma.Allocation,
	texture_image_view:  vk.ImageView,
	texture_sampler:     vk.Sampler,
	descriptor_set:      vk.DescriptorSet,
}

create_texture_image :: proc(path: cstring) -> (texture: VkTexture) {
	w, h: i32
	pixels := stbi.load(path, &w, &h, nil, 4)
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

	vk_check(
		vma.CreateImage(
			vk_context.allocator,
			img_create_info,
			img_alloc_create_info,
			&texture.texture_image,
			&texture.texture_image_alloc,
			nil,
		),
		"unable to create image",
	)

	transition_image(texture.texture_image, .R8G8B8A8_SRGB, .UNDEFINED, .TRANSFER_DST_OPTIMAL)
	copy_buffer_to_image(staging_buffer, texture.texture_image, u32(w), u32(h))
	transition_image(
		texture.texture_image,
		.R8G8B8A8_SRGB,
		.TRANSFER_DST_OPTIMAL,
		.SHADER_READ_ONLY_OPTIMAL,
	)

	vma.DestroyBuffer(vk_context.allocator, staging_buffer, alloc)

	return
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

copy_buffer_to_image :: proc(buffer: vk.Buffer, image: vk.Image, w, h: u32) {
	cmd_buf := begin_single_time_commands()

	region := vk.BufferImageCopy {
		bufferOffset = 0,
		bufferRowLength = 0,
		bufferImageHeight = 0,
		imageSubresource = {
			aspectMask = {.COLOR},
			mipLevel = 0,
			baseArrayLayer = 0,
			layerCount = 1,
		},
		imageOffset = {0, 0, 0},
		imageExtent = {width = w, height = h, depth = 1},
	}

	vk.CmdCopyBufferToImage(cmd_buf, buffer, image, .TRANSFER_DST_OPTIMAL, 1, &region)

	end_single_time_commands(cmd_buf)
}

create_texture_image_view :: proc(texture: ^VkTexture) {
	view_info := vk.ImageViewCreateInfo {
		sType = .IMAGE_VIEW_CREATE_INFO,
		image = texture.texture_image,
		viewType = .D2,
		format = .R8G8B8A8_SRGB,
		subresourceRange = {
			aspectMask = {.COLOR},
			baseMipLevel = 0,
			levelCount = 1,
			baseArrayLayer = 0,
			layerCount = 1,
		},
	}

	vk_check(
		vk.CreateImageView(device(), &view_info, nil, &texture.texture_image_view),
		"failed to create texture image view",
	)
}

create_texture_sampler :: proc(texture: ^VkTexture) {
	properties: vk.PhysicalDeviceProperties
	vk.GetPhysicalDeviceProperties(vk_context.physical_device.vk_physical_device, &properties)

	sampler_info := vk.SamplerCreateInfo {
		sType                   = .SAMPLER_CREATE_INFO,
		magFilter               = .LINEAR,
		minFilter               = .LINEAR,
		addressModeU            = .REPEAT,
		addressModeV            = .REPEAT,
		addressModeW            = .REPEAT,
		anisotropyEnable        = true,
		maxAnisotropy           = properties.limits.maxSamplerAnisotropy,
		borderColor             = .INT_OPAQUE_BLACK,
		unnormalizedCoordinates = false,
		compareEnable           = false,
		compareOp               = .ALWAYS,
		mipmapMode              = .LINEAR,
		mipLodBias              = 0,
		minLod                  = 0,
		maxLod                  = 0,
	}

	vk_check(
		vk.CreateSampler(device(), &sampler_info, nil, &texture.texture_sampler),
		"unable to create sampler",
	)
}

vk_load_texture :: proc(path: cstring) -> (texture: VkTexture) {
	texture = create_texture_image(path)
	create_texture_image_view(&texture)
	create_texture_sampler(&texture)
	texture.descriptor_set = create_texture_descriptor_sets(&texture)
	return
}

vk_destroy_texture :: proc(texture: ^VkTexture) {
	vk.DeviceWaitIdle(device())
	vk.DestroySampler(device(), texture.texture_sampler, nil)
	vk.DestroyImageView(device(), texture.texture_image_view, nil)

	vma.DestroyImage(vk_context.allocator, texture.texture_image, texture.texture_image_alloc)
}
