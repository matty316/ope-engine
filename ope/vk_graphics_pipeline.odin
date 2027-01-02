package ope

import "core:slice"

import vk "vendor:vulkan"

@(private)
SHADER :: #load("../shaders/shader.spv")

@(private)
create_graphics_pipeline :: proc() {
	shader_module := create_shader_module(SHADER)
	defer vk.DestroyShaderModule(vk_context.device.vk_device, shader_module, nil)
	vert_shader_stage_info := vk.PipelineShaderStageCreateInfo {
		sType  = .PIPELINE_SHADER_STAGE_CREATE_INFO,
		stage  = {.VERTEX},
		module = shader_module,
		pName  = "vertMain",
	}
	frag_shader_stage_info := vk.PipelineShaderStageCreateInfo {
		sType  = .PIPELINE_SHADER_STAGE_CREATE_INFO,
		stage  = {.FRAGMENT},
		module = shader_module,
		pName  = "fragMain",
	}
	shader_stages: []vk.PipelineShaderStageCreateInfo = {
		vert_shader_stage_info,
		frag_shader_stage_info,
	}

	dynamic_states: []vk.DynamicState = {vk.DynamicState.VIEWPORT, vk.DynamicState.SCISSOR}
	dynamic_state := vk.PipelineDynamicStateCreateInfo {
		sType             = .PIPELINE_DYNAMIC_STATE_CREATE_INFO,
		dynamicStateCount = u32(len(dynamic_states)),
		pDynamicStates    = raw_data(dynamic_states),
	}

	binding_desc := get_binding_description()
	attr_desc := get_attr_descriptions()

	vertex_input_info := vk.PipelineVertexInputStateCreateInfo {
		sType                           = .PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO,
		vertexBindingDescriptionCount   = 1,
		pVertexBindingDescriptions      = &binding_desc,
		vertexAttributeDescriptionCount = u32(len(attr_desc)),
		pVertexAttributeDescriptions    = &attr_desc[0],
	}

	input_assembly := vk.PipelineInputAssemblyStateCreateInfo {
		sType    = .PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO,
		topology = .TRIANGLE_LIST,
	}

	viewport_state := vk.PipelineViewportStateCreateInfo {
		sType         = .PIPELINE_VIEWPORT_STATE_CREATE_INFO,
		viewportCount = 1,
		scissorCount  = 1,
	}

	rasterizer := vk.PipelineRasterizationStateCreateInfo {
		sType                   = .PIPELINE_RASTERIZATION_STATE_CREATE_INFO,
		depthClampEnable        = false,
		rasterizerDiscardEnable = false,
		polygonMode             = .FILL,
		cullMode                = {.BACK},
		frontFace               = .COUNTER_CLOCKWISE,
		depthBiasEnable         = false,
		lineWidth               = 1,
	}

	depth_stencil := vk.PipelineDepthStencilStateCreateInfo {
		sType                 = .PIPELINE_DEPTH_STENCIL_STATE_CREATE_INFO,
		depthTestEnable       = true,
		depthWriteEnable      = true,
		depthCompareOp        = .LESS,
		depthBoundsTestEnable = false,
		stencilTestEnable     = false,
	}

	multisampling := vk.PipelineMultisampleStateCreateInfo {
		sType                = .PIPELINE_MULTISAMPLE_STATE_CREATE_INFO,
		rasterizationSamples = {vk_context.msaa_samples},
		sampleShadingEnable  = true,
		minSampleShading     = 0.2,
	}

	color_blend_attachment := vk.PipelineColorBlendAttachmentState {
		blendEnable    = false,
		colorWriteMask = {.R, .G, .B, .A},
	}

	color_blending := vk.PipelineColorBlendStateCreateInfo {
		sType           = .PIPELINE_COLOR_BLEND_STATE_CREATE_INFO,
		logicOpEnable   = false,
		logicOp         = .COPY,
		attachmentCount = 1,
		pAttachments    = &color_blend_attachment,
	}

	push_constants_range := []vk.PushConstantRange {
		{stageFlags = {.VERTEX, .FRAGMENT}, offset = 0, size = size_of(PushConstants)},
	}

	set_layouts := [2]vk.DescriptorSetLayout {
		vk_context.ubo_set_layout,
		vk_context.texture_set_layout,
	}

	pipeline_layout_create_info := vk.PipelineLayoutCreateInfo {
		sType                  = .PIPELINE_LAYOUT_CREATE_INFO,
		setLayoutCount         = 2,
		pSetLayouts            = &set_layouts[0],
		pushConstantRangeCount = u32(len(push_constants_range)),
		pPushConstantRanges    = raw_data(push_constants_range),
	}

	vk_check(
		vk.CreatePipelineLayout(
			vk_context.device.vk_device,
			&pipeline_layout_create_info,
			nil,
			&vk_context.pipeline_layout,
		),
		"unable to create pipeline layout",
	)

	rendering_create_info := vk.PipelineRenderingCreateInfo {
		sType                   = .PIPELINE_RENDERING_CREATE_INFO,
		colorAttachmentCount    = 1,
		pColorAttachmentFormats = &vk_context.swapchain.vk_image_format,
		depthAttachmentFormat   = find_depth_format(),
	}

	graphics_pipeline_create_info := vk.GraphicsPipelineCreateInfo {
		sType               = .GRAPHICS_PIPELINE_CREATE_INFO,
		stageCount          = u32(len(shader_stages)),
		pStages             = raw_data(shader_stages),
		pVertexInputState   = &vertex_input_info,
		pInputAssemblyState = &input_assembly,
		pViewportState      = &viewport_state,
		pRasterizationState = &rasterizer,
		pDepthStencilState  = &depth_stencil,
		pMultisampleState   = &multisampling,
		pColorBlendState    = &color_blending,
		pDynamicState       = &dynamic_state,
		layout              = vk_context.pipeline_layout,
		renderPass          = 0,
		pNext               = &rendering_create_info,
	}

	vk_check(
		vk.CreateGraphicsPipelines(
			vk_context.device.vk_device,
			0,
			1,
			&graphics_pipeline_create_info,
			nil,
			&vk_context.graphics_pipeline,
		),
		"unable to create pipeline",
	)
}

@(private)
create_shader_module :: proc(code: []byte) -> (module: vk.ShaderModule) {
	as_u32 := slice.reinterpret([]u32, code)

	create_info := vk.ShaderModuleCreateInfo {
		sType    = .SHADER_MODULE_CREATE_INFO,
		codeSize = len(code),
		pCode    = raw_data(as_u32),
	}

	vk_check(
		vk.CreateShaderModule(vk_context.device.vk_device, &create_info, nil, &module),
		"unable to create shader module",
	)
	return
}

@(private)
create_descriptor_pool :: proc() {
	pool_sizes := []vk.DescriptorPoolSize {
		{type = .UNIFORM_BUFFER, descriptorCount = u32(MAX_FRAMES_IN_FLIGHT)},
		{type = .COMBINED_IMAGE_SAMPLER, descriptorCount = u32(MAX_TEXTURES)},
	}

	pool_info := vk.DescriptorPoolCreateInfo {
		sType         = .DESCRIPTOR_POOL_CREATE_INFO,
		poolSizeCount = u32(len(pool_sizes)),
		pPoolSizes    = raw_data(pool_sizes),
		maxSets       = u32(MAX_FRAMES_IN_FLIGHT + MAX_TEXTURES),
	}

	vk_check(
		vk.CreateDescriptorPool(device(), &pool_info, nil, &vk_context.descriptor_pool),
		"unable to create desacriptor pool",
	)
}

@(private)
create_descriptor_set_layout :: proc() {
	// 1. Set 0 Layout: UBO (binding = 0)
	ubo_layout_binding := vk.DescriptorSetLayoutBinding {
		binding         = 0,
		descriptorCount = 1,
		descriptorType  = .UNIFORM_BUFFER,
		stageFlags      = {.VERTEX},
	}

	ubo_layout_info := vk.DescriptorSetLayoutCreateInfo {
		sType        = .DESCRIPTOR_SET_LAYOUT_CREATE_INFO,
		bindingCount = 1,
		pBindings    = &ubo_layout_binding,
	}

	vk_check(
		vk.CreateDescriptorSetLayout(device(), &ubo_layout_info, nil, &vk_context.ubo_set_layout),
		"unable to create ubo descriptor set layout",
	)

	// 2. Set 1 Layout: Texture Sampler (binding = 0)
	sampler_layout_binding := vk.DescriptorSetLayoutBinding {
		binding         = 0,
		descriptorCount = 1,
		descriptorType  = .COMBINED_IMAGE_SAMPLER,
		stageFlags      = {.FRAGMENT},
	}

	texture_layout_info := vk.DescriptorSetLayoutCreateInfo {
		sType        = .DESCRIPTOR_SET_LAYOUT_CREATE_INFO,
		bindingCount = 1,
		pBindings    = &sampler_layout_binding,
	}

	vk_check(
		vk.CreateDescriptorSetLayout(
			device(),
			&texture_layout_info,
			nil,
			&vk_context.texture_set_layout,
		),
		"unable to create texture descriptor set layout",
	)
}

@(private)
create_uniform_descriptor_sets :: proc() {
	layouts: [MAX_FRAMES_IN_FLIGHT]vk.DescriptorSetLayout
	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		layouts[i] = vk_context.ubo_set_layout
	}

	alloc_info := vk.DescriptorSetAllocateInfo {
		sType              = .DESCRIPTOR_SET_ALLOCATE_INFO,
		descriptorPool     = vk_context.descriptor_pool,
		descriptorSetCount = u32(MAX_FRAMES_IN_FLIGHT),
		pSetLayouts        = &layouts[0],
	}

	vk_check(
		vk.AllocateDescriptorSets(device(), &alloc_info, &vk_context.descriptor_sets[0]),
		"unable to allocate descriptor sets",
	)

	for i in 0 ..< MAX_FRAMES_IN_FLIGHT {
		buffer_info := vk.DescriptorBufferInfo {
			buffer = vk_context.uniform_buffers[i],
			offset = 0,
			range  = size_of(UBO),
		}

		descriptor_writes := [1]vk.WriteDescriptorSet {
			{
				sType = .WRITE_DESCRIPTOR_SET,
				dstSet = vk_context.descriptor_sets[i],
				dstBinding = 0,
				dstArrayElement = 0,
				descriptorType = .UNIFORM_BUFFER,
				descriptorCount = 1,
				pBufferInfo = &buffer_info,
			},
		}

		vk.UpdateDescriptorSets(
			device(),
			u32(len(descriptor_writes)),
			&descriptor_writes[0],
			0,
			nil,
		)
	}
}

@(private)
create_texture_descriptor_sets :: proc(texture: ^VkTexture) -> (descriptor_set: vk.DescriptorSet) {
	alloc_info := vk.DescriptorSetAllocateInfo {
		sType              = .DESCRIPTOR_SET_ALLOCATE_INFO,
		descriptorPool     = vk_context.descriptor_pool,
		descriptorSetCount = 1,
		pSetLayouts        = &vk_context.texture_set_layout,
	}

	vk_check(
		vk.AllocateDescriptorSets(device(), &alloc_info, &descriptor_set),
		"unable to allocate image descriptor set",
	)

	image_info := vk.DescriptorImageInfo {
		imageLayout = .SHADER_READ_ONLY_OPTIMAL,
		imageView   = texture.texture_image_view,
		sampler     = texture.texture_sampler,
	}

	descriptor_writes := [1]vk.WriteDescriptorSet {
		{
			sType = .WRITE_DESCRIPTOR_SET,
			dstSet = descriptor_set,
			dstBinding = 0,
			dstArrayElement = 0,
			descriptorType = .COMBINED_IMAGE_SAMPLER,
			descriptorCount = 1,
			pImageInfo = &image_info,
		},
	}

	vk.UpdateDescriptorSets(device(), u32(len(descriptor_writes)), &descriptor_writes[0], 0, nil)
	return
}
