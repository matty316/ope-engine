package ope

init :: proc() {
	init_vulkan()
}

cleanup :: proc() {
	vk_cleanup()
}
