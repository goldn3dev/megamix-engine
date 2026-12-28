#pragma header
uniform float amount;
void main() { gl_FragColor = flixel_texture2D(bitmap, openfl_TextureCoordv) * vec4(amount, 1.0, 1.0, 1.0); }
