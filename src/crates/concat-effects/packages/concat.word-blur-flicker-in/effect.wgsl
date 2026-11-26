struct Params { duration: f32 }

// Each word flickers into place, blinking on and off as it sharpens out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // No transform in this one: the blur samples around the
    // input point itself, like text-blur-in does.
    let coord = uv;
    // The same 3x3 box blur text-blur-in uses: at full progress the
    // radius is 0, so all nine taps read the same pixel and the
    // picture is exactly sharp.
    let r = texel() * (1.0 - w) * 8.0;
    var sum = vec4<f32>(0.0);
    for (var y: i32 = -1; y <= 1; y++) {
        for (var x: i32 = -1; x <= 1; x++) {
            sum += sample(coord + vec2<f32>(f32(x), f32(y)) * r);
        }
    }
    let c = sum / 9.0;
    // The flicker-blur-in formula: a binary blink that is either at
    // full brightness or at half, and whose envelope dies out as the
    // word arrives. At w = 1 it is exactly 1.0, so the word settles
    // at its true brightness.
    let flicker = 1.0 - 0.5 * (1.0 - w) * step(0.5, fract(sin(w * 40.0) * 43758.5453));
    return vec4<f32>(c.rgb * flicker * w, c.a * w);
}
