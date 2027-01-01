package ope

Texture :: union {
	VkTexture,
}

load_texture :: proc(path: cstring) -> Texture {
	return vk_load_texture(path)
}

destroy_texture :: proc(texture: ^Texture) {
	switch &t in texture {
	case VkTexture:
		vk_destroy_texture(&t)
	}
}
