package ope

import "core:fmt"
import "core:math"
import "core:mem"
import "core:os"

import vma "../lib/vma"
import stbi "vendor:stb/image"
import vk "vendor:vulkan"

@(private)
MAX_TEXTURES :: 100

@(private)
VkTexture :: struct {
	texture_image:       vk.Image,
	texture_image_alloc: vma.Allocation,
	texture_image_view:  vk.ImageView,
	texture_sampler:     vk.Sampler,
	descriptor_set:      vk.DescriptorSet,
	mip_levels:          u32,
}

@(private)
create_texture_image :: proc(path: cstring) -> (texture: VkTexture) {
	w, h: i32
	pixels := stbi.load(path, &w, &h, nil, 4)
	size := w * h * 4
	if pixels == nil {
		fmt.eprintfln("unable to load image")
		os.exit(1)
	}

	texture.mip_levels = u32(math.floor(math.log2(math.max(f32(w), f32(h))))) + 1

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
		texture.mip_levels,
		.R8G8B8A8_SRGB,
		.OPTIMAL,
		{.TRANSFER_DST, .SAMPLED, .TRANSFER_SRC},
		&texture.texture_image,
		&texture.texture_image_alloc,
	)

	transition_image(
		texture.texture_image,
		.R8G8B8A8_SRGB,
		.UNDEFINED,
		.TRANSFER_DST_OPTIMAL,
		texture.mip_levels,
	)
	copy_buffer_to_image(staging_buffer, texture.texture_image, u32(w), u32(h))
	generate_mipmaps(texture.texture_image, .R8G8B8A8_SRGB, w, h, texture.mip_levels)

	vma.DestroyBuffer(vk_context.allocator, staging_buffer, alloc)

	return
}

@(private)
generate_mipmaps :: proc(image: vk.Image, format: vk.Format, w, h: i32, mip_levels: u32) {
	props: vk.FormatProperties
	vk.GetPhysicalDeviceFormatProperties(
		vk_context.physical_device.vk_physical_device,
		format,
		&props,
	)

	if .SAMPLED_IMAGE_FILTER_LINEAR not_in props.optimalTilingFeatures {
		fmt.println("texture image format does not support linear blitting")
		os.exit(1)
	}

	cmd_buf := begin_single_time_commands()

	barrier := vk.ImageMemoryBarrier {
		sType = .IMAGE_MEMORY_BARRIER,
		image = image,
		srcQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		dstQueueFamilyIndex = vk.QUEUE_FAMILY_IGNORED,
		subresourceRange = {
			aspectMask = {.COLOR},
			baseArrayLayer = 0,
			layerCount = 1,
			levelCount = 1,
		},
	}

	mip_w := w
	mip_h := h

	for i in 1 ..< mip_levels {
		barrier.subresourceRange.baseMipLevel = i - 1
		barrier.oldLayout = .TRANSFER_DST_OPTIMAL
		barrier.newLayout = .TRANSFER_SRC_OPTIMAL
		barrier.srcAccessMask = {.TRANSFER_WRITE}
		barrier.dstAccessMask = {.TRANSFER_READ}

		vk.CmdPipelineBarrier(cmd_buf, {.TRANSFER}, {.TRANSFER}, {}, 0, nil, 0, nil, 1, &barrier)

		blit := vk.ImageBlit {
			srcOffsets = {{0, 0, 0}, {mip_w, mip_h, 1}},
			srcSubresource = {
				aspectMask = {.COLOR},
				mipLevel = i - 1,
				baseArrayLayer = 0,
				layerCount = 1,
			},
			dstOffsets = {{0, 0, 0}, {mip_w > 1 ? mip_w / 2 : 1, mip_h > 1 ? mip_h / 2 : 1, 1}},
			dstSubresource = {
				aspectMask = {.COLOR},
				mipLevel = i,
				baseArrayLayer = 0,
				layerCount = 1,
			},
		}

		vk.CmdBlitImage(
			cmd_buf,
			image,
			.TRANSFER_SRC_OPTIMAL,
			image,
			.TRANSFER_DST_OPTIMAL,
			1,
			&blit,
			.LINEAR,
		)

		barrier.oldLayout = .TRANSFER_SRC_OPTIMAL
		barrier.newLayout = .SHADER_READ_ONLY_OPTIMAL
		barrier.srcAccessMask = {.TRANSFER_READ}
		barrier.dstAccessMask = {.SHADER_READ}

		vk.CmdPipelineBarrier(
			cmd_buf,
			{.TRANSFER},
			{.FRAGMENT_SHADER},
			{},
			0,
			nil,
			0,
			nil,
			1,
			&barrier,
		)

		if mip_w > 1 do mip_w /= 2
		if mip_h > 1 do mip_h /= 2
	}

	barrier.subresourceRange.baseMipLevel = mip_levels - 1
	barrier.oldLayout = .TRANSFER_DST_OPTIMAL
	barrier.newLayout = .SHADER_READ_ONLY_OPTIMAL
	barrier.srcAccessMask = {.TRANSFER_WRITE}
	barrier.dstAccessMask = {.SHADER_READ}

	vk.CmdPipelineBarrier(
		cmd_buf,
		{.TRANSFER},
		{.FRAGMENT_SHADER},
		{},
		0,
		nil,
		0,
		nil,
		1,
		&barrier,
	)

	end_single_time_commands(cmd_buf)
}

@(private)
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

@(private)
create_texture_image_view :: proc(texture: ^VkTexture) {
	texture.texture_image_view = create_image_view(
		texture.texture_image,
		.R8G8B8A8_SRGB,
		{.COLOR},
		texture.mip_levels,
	)
}

@(private)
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
		maxLod                  = vk.LOD_CLAMP_NONE,
	}

	vk_check(
		vk.CreateSampler(device(), &sampler_info, nil, &texture.texture_sampler),
		"unable to create sampler",
	)
}

@(private)
vk_load_texture :: proc(path: cstring) -> (texture: VkTexture) {
	texture = create_texture_image(path)
	create_texture_image_view(&texture)
	create_texture_sampler(&texture)
	texture.descriptor_set = create_texture_descriptor_sets(&texture)
	return
}

@(private)
vk_destroy_texture :: proc(texture: ^VkTexture) {
	vk.DeviceWaitIdle(device())
	vk.DestroySampler(device(), texture.texture_sampler, nil)
	vk.DestroyImageView(device(), texture.texture_image_view, nil)

	vma.DestroyImage(vk_context.allocator, texture.texture_image, texture.texture_image_alloc)
}
