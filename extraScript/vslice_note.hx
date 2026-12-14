import flixel.FlxSprite;

var testGhosts:Array<FlxSprite> = [];

var ghostShaderSource = '
#pragma header

uniform vec3 r;
uniform vec3 g;
uniform vec3 b;
uniform float mult;
uniform float saturation;

vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void main() {
    vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);

    if (color.a <= 0.0) {
        gl_FragColor = vec4(0.0);
        return;
    }

    if (mult != 0.0) {
        vec3 mapped = min(
            color.r * r + color.g * g + color.b * b,
            vec3(1.0)
        );
        color.rgb = mix(color.rgb, mapped, mult);
    }

    vec3 hsv = rgb2hsv(color.rgb);
    hsv.y *= saturation;
    color.rgb = hsv2rgb(hsv);

    gl_FragColor = color;
}';

function goodNoteHit(note) {
    if (note == null || note.isSustainNote || note.isSustainEnd) return;
    if (note.rating != "bad" && note.rating != "shit") return;

    var ps = PlayState.instance;
    if (ps == null) return;

    var ghost = new FlxSprite(note.x, note.y);
    ghost.frames = note.frames;
    ghost.frame = note.frame;
    ghost.scale.set(note.scale.x, note.scale.y);
    ghost.updateHitbox();
    ghost.angle = note.angle;
    ghost.flipX = note.flipX;
    ghost.flipY = note.flipY;
    ghost.offset.set(note.offset.x, note.offset.y);
    ghost.antialiasing = note.antialiasing;
    ghost.scrollFactor.set(0, 0);
    ghost.cameras = [ps.camHUD];
    ghost.alpha = 0.5;

    ps.add(ghost);
    testGhosts.push(ghost);

    try {
        var shaderClass = Type.resolveClass("flixel.addons.display.FlxRuntimeShader");
        if (shaderClass == null) throw "FlxRuntimeShader unavailable";

        var shader = Type.createInstance(shaderClass, [ghostShaderSource]);

        if (note.rgbShader != null && note.rgbShader.enabled) {
            var rc = Std.int(note.rgbShader.r);
            var gc = Std.int(note.rgbShader.g);
            var bc = Std.int(note.rgbShader.b);

            shader.setFloatArray("r", [
                ((rc >> 16) & 255) / 255,
                ((rc >> 8) & 255) / 255,
                (rc & 255) / 255
            ]);

            shader.setFloatArray("g", [
                ((gc >> 16) & 255) / 255,
                ((gc >> 8) & 255) / 255,
                (gc & 255) / 255
            ]);

            shader.setFloatArray("b", [
                ((bc >> 16) & 255) / 255,
                ((bc >> 8) & 255) / 255,
                (bc & 255) / 255
            ]);

            shader.setFloat("mult", note.rgbShader.mult);
        } else {
            shader.setFloatArray("r", [1, 0, 0]);
            shader.setFloatArray("g", [0, 1, 0]);
            shader.setFloatArray("b", [0, 0, 1]);
            shader.setFloat("mult", 0);
        }

        shader.setFloat("saturation", 0.2);
        ghost.shader = shader;
    } catch (e:Dynamic) {
        trace("Ghost shader error: " + e);
    }
}

function onUpdate(elapsed:Float) {
    var ps = PlayState.instance;
    if (ps == null) return;

    var speed = Reflect.field(ps, "songSpeed");
    if (speed == null) return;

    for (ghost in testGhosts)
        if (ClientPrefs.data.downScroll) ghost.velocity.y = 450 * speed;
        else ghost.velocity.y = -450 * speed;
}