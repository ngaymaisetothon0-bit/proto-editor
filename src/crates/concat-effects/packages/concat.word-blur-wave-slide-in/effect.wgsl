struct Params { duration: f32 }

// Each word slides down into place while rippling like a wave travelling across the picture, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The wave from word-blur-wave-in and the slide from
    // word-blur-slide-in, both driven by the same per-word progress.
    // The wave is a ripple that varies across the picture, the slide
    // is a uniform shift, so the word slides down while rippling. At
    // w = 1 both are 0, so the word sits at its rest place.
    let ripple = (1.0 - w) * 0.02 * sin(uv.x * 20.0 + w * 12.5663706);
    let slide = (1.0 - w) * 0.2;
    let coord = uv + vec2<f32>(0.0, ripple + slide);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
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
    return vec4<f32>(c.rgb * w, c.a * w);
}
