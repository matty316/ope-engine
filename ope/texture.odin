package ope

Texture :: union {
	VkTexture,
}

load_texture :: proc(path: cstring) -> Texture {
	if backend(.Vulkan) {
		return vk_load_texture(path)
	}
	return {}
}

destroy_texture :: proc(texture: ^Texture) {
	if backend(.Vulkan) {
		switch &t in texture {
		case VkTexture:
			vk_destroy_texture(&t)
		}
	}
}
