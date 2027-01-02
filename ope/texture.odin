package ope

import "core:fmt"
import "core:os"

import stbi "vendor:stb/image"

when ODIN_OS == .Darwin {
	Texture :: union {
		VkTexture,
		MtlTexture,
	}
} else {
	Texture :: union {
		VkTexture,
	}
}

load_texture :: proc(path: cstring) -> Texture {
	if backend(.Vulkan) {
		return vk_load_texture(path)
	} else {
		when ODIN_OS == .Darwin {
			return mtl_load_texture(path)
		} else {
			return {}
		}
	}
}

destroy_texture :: proc(texture: ^Texture) {
	if backend(.Vulkan) {
		vk_destroy_texture(&texture.(VkTexture))
	} else {
		when ODIN_OS == .Darwin {
			texture.(MtlTexture).texture->release()
		}
	}
}

load_image :: proc(path: cstring) -> (pixels: [^]byte, w, h, size: i32) {
	pixels = stbi.load(path, &w, &h, nil, 4)
	size = w * h * 4
	if pixels == nil {
		fmt.eprintfln("unable to load image")
		os.exit(1)
	}
	return
}
