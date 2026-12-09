#pragma header

// A singer's reflection on wet ground. The bitmap is the singer standing; heights are in pixels from the bitmap's top.
uniform float iTime;
uniform float texHeight;
uniform float quadTop;
uniform float quadHeight;
uniform float groundLeft;
uniform float groundRight;
uniform float fadeLength;

float rand(vec2 co)
{
	return fract(sin(dot(co.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

void main()
{
	vec2 uv = openfl_TextureCoordv;
	float ground = mix(groundLeft, groundRight, uv.x);
	float depth = quadTop + uv.y * quadHeight - ground;
	if (depth < 0.0) discard;

	uv.y = (ground - depth / 0.75) / texHeight + sin(uv.x * 56.0 + iTime * 3.0) * 0.008;
	float px = 3.0 / openfl_TextureSize.x;
	vec4 refl = flixel_texture2D(bitmap, uv) * 2.0;
	refl += flixel_texture2D(bitmap, uv + vec2(-2.0 * px, 0.0));
	refl += flixel_texture2D(bitmap, uv + vec2(-px, 0.0));
	refl += flixel_texture2D(bitmap, uv + vec2(px, 0.0));
	refl += flixel_texture2D(bitmap, uv + vec2(2.0 * px, 0.0));
	refl /= 6.0;
	refl.rgb *= 0.45;

	float lum = dot(refl.rgb, vec3(0.299, 0.587, 0.114));
	refl.rgb += vec3(step(0.995, rand(floor(uv * 350.0) + floor(iTime * 8.0))) * smoothstep(0.55, 1.0, lum) * 0.45);

	gl_FragColor = refl * smoothstep(0.0, 1.0, 1.0 - depth / fadeLength);
}
