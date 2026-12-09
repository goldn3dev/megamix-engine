#pragma header

// Only the light on a singer's upper edge, to be added to it
uniform float strength;
uniform float red;
uniform float green;
uniform float blue;

void main()
{
	vec2 away = vec2(cos(radians(115.0)), -sin(radians(115.0))) * 20.0 / openfl_TextureSize;
	float here = texture2D(bitmap, openfl_TextureCoordv).a;
	float there = texture2D(bitmap, openfl_TextureCoordv + away).a;
	gl_FragColor = vec4(red, green, blue, 1.0) * here * (1.0 - there) * strength;
}
