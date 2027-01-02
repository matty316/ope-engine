#+build darwin
package ope

import ns "core:sys/darwin/Foundation"
import mtl "vendor:darwin/Metal"
import stbi "vendor:stb/image"

MtlTexture :: struct {
	texture: ^mtl.Texture,
}

mtl_load_texture :: proc(path: cstring) -> (texture: MtlTexture) {
	pixels, w, h, size := load_image(path)
	defer stbi.image_free(pixels)

	tex_desc := mtl.TextureDescriptor.alloc()->init()
	defer tex_desc->release()
	tex_desc->setPixelFormat(.RGBA8Unorm)
	tex_desc->setWidth(ns.UInteger(w))
	tex_desc->setHeight(ns.UInteger(h))

	texture.texture = mtl_context.device->newTextureWithDescriptor(tex_desc)

	region := mtl.Region{{0, 0, 0}, {ns.UInteger(w), ns.UInteger(h), 1}}
	bytes_per_row := 4 * w

	texture.texture->replaceRegion(region, 0, pixels, ns.UInteger(bytes_per_row))
	return texture
}
