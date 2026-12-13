
#pragma header

uniform vec3 arrowColor;

void main()
{
    vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);

    if (color.a <= 0.0) {
        gl_FragColor = color;
        return;
    }

    float outerMask = color.r;
    float innerMask = color.g;

    vec3 result = arrowColor * outerMask + vec3(1.0) * innerMask;

    color.rgb = clamp(result, 0.0, 1.0);
    gl_FragColor = color;
}
