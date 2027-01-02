package ope

import vk "vendor:vulkan"

@(private)
create_depth_resources :: proc() {
	depth_format := find_depth_format()
	create_image(
		vk_context.swapchain.vk_extent.width,
		vk_context.swapchain.vk_extent.height,
		1,
		{vk_context.msaa_samples},
		depth_format,
		.OPTIMAL,
		{.DEPTH_STENCIL_ATTACHMENT},
		&vk_context.depth_image,
		&vk_context.depth_image_alloc,
	)
	vk_context.depth_image_view = create_image_view(
		vk_context.depth_image,
		depth_format,
		{.DEPTH},
		1,
	)
}

@(private)
find_depth_format :: proc() -> vk.Format {
	return find_supported_format(
		{.D32_SFLOAT, .D32_SFLOAT_S8_UINT, .D24_UNORM_S8_UINT},
		.OPTIMAL,
		{.DEPTH_STENCIL_ATTACHMENT},
	)
}

@(private)
has_stencil_component :: proc(format: vk.Format) -> bool {
	return format == .D32_SFLOAT_S8_UINT || format == .D24_UNORM_S8_UINT
}
