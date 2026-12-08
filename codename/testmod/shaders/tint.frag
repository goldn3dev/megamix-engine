#pragma header
uniform float strength;
void main() {
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	gl_FragColor = vec4(mix(color.rgb, vec3(1.0, 0.2, 0.2) * color.a, strength), color.a);
}
