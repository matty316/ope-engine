package ope

Texture :: union {
	VkTexture,
}

load_texture :: proc(path: cstring) -> Texture {
	return vk_load_texture(path)
}

destroy_texture :: proc(texture: ^Texture) {
	vk_destroy_texture(&texture.(VkTexture))
}
