struct Params { duration: f32 }

// Each word trembles into place, shaking fast in both directions as it settles, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The shake from concat.shake-in, driven by the per-word
    // progress instead of the absolute clip time: each word
    // trembles on its own clock as it enters. A 2D smooth sine
    // jitter, amplitude 0.02 - distinct from glitch (a
    // horizontal-only step jitter, amplitude 0.1) and sway (a
    // horizontal-only smooth sine, amplitude 0.3, ~1.5 cycles).
    // At w = 1 the envelope (1 - w) is exactly 0, so the offset
    // is exactly (0, 0) and the word sits at its rest place.
    let offset = (1.0 - w) * 0.02 * vec2<f32>(sin(w * 40.0), cos(w * 31.0));
    let coord = uv + offset;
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
