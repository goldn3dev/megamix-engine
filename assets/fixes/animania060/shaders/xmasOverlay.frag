#pragma header

// Puts a picture over the whole camera with overlay blending, which sprites can't do
uniform sampler2D picture;
uniform vec4 view; // the part of the picture that's on screen: corner and size, from 0 to 1

void main()
{
	vec4 color = texture2D(bitmap, openfl_TextureCoordv);
	vec4 over = texture2D(picture, clamp(view.xy + openfl_TextureCoordv * view.zw, 0.0, 1.0));
	vec3 c = over.a > 0.0 ? over.rgb / over.a : vec3(0.0);
	vec3 result = mix(2.0 * color.rgb * c, 1.0 - 2.0 * (1.0 - color.rgb) * (1.0 - c), step(0.5, color.rgb));
	gl_FragColor = vec4(mix(color.rgb, result, over.a), color.a);
}
