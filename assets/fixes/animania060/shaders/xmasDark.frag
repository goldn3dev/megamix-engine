#pragma header

// hsvBlended as eggnog uses it: the hue turned by -35, times 0xCC7D6EB8
const mat3 hueM1 = mat3(0.213, 0.213, 0.213, 0.715, 0.715, 0.715, 0.072, 0.072, 0.072);
const mat3 hueM2 = mat3(0.787, -0.213, -0.213, -0.715, 0.285, -0.715, -0.072, -0.072, 0.928);
const mat3 hueM3 = mat3(-0.213, 0.143, -0.787, -0.715, 0.140, 0.715, 0.928, -0.283, 0.072);
const vec3 tint = vec3(0.592, 0.545, 0.777);

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	if(color.a > 0.0)
	{
		float angle = radians(-35.0);
		vec3 rgb = (hueM1 + cos(angle) * hueM2 + sin(angle) * hueM3) * (color.rgb / color.a);
		color.rgb = clamp(rgb, 0.0, 1.0) * tint * color.a;
	}
	gl_FragColor = color;
}
