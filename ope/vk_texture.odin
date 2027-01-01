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

	create_image(
		u32(w),
		u32(h),
		.R8G8B8A8_SRGB,
		.OPTIMAL,
		{.TRANSFER_DST, .SAMPLED},
		&texture.texture_image,
		&texture.texture_image_alloc,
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
	texture.texture_image_view = create_image_view(texture.texture_image, .R8G8B8A8_SRGB, {.COLOR})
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
