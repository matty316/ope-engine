package ope

import vk "vendor:vulkan"

@(private)
vk_get_max_usable_sample_count :: proc() -> vk.SampleCountFlag {
	props: vk.PhysicalDeviceProperties
	vk.GetPhysicalDeviceProperties(vk_context.physical_device.vk_physical_device, &props)

	counts := props.limits.framebufferColorSampleCounts & props.limits.framebufferDepthSampleCounts

	if ._64 in counts do return ._64
	if ._32 in counts do return ._32
	if ._16 in counts do return ._16
	if ._8 in counts do return ._8
	if ._4 in counts do return ._4
	if ._2 in counts do return ._2
	return ._1
}

@(private)
create_color_resources :: proc() {
	format := vk_context.swapchain.vk_image_format
	create_image(
		vk_context.swapchain.vk_extent.width,
		vk_context.swapchain.vk_extent.height,
		1,
		{vk_context.msaa_samples},
		format,
		.OPTIMAL,
		{.TRANSIENT_ATTACHMENT, .COLOR_ATTACHMENT},
		&vk_context.color_image,
		&vk_context.color_image_alloc,
	)
	vk_context.color_image_view = create_image_view(vk_context.color_image, format, {.COLOR}, 1)
}
