#pragma header
#include "common.glsl"
uniform float amount = 1.0;

void main() {
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	gl_FragColor = vec4(mix(color.rgb, flip(color.rgb) * color.a, amount), color.a);
}
