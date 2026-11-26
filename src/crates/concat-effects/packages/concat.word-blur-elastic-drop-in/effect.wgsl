struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Standard easeOutElastic: overshoots past 1.0 (peaks at ~1.3536),
// dips just below it (~0.875), and settles at exactly 1.0 - the
// title wobbles like a rubber band before it rests. The piecewise
// guards make the endpoints exactly 0 and 1 (the plain formula
// leaves ~1e-16 noise at x = 0).
fn ease_out_elastic(x: f32) -> f32 {
    if (x <= 0.0) {
        return 0.0;
    }
    if (x >= 1.0) {
        return 1.0;
    }
    let c4 = 6.2831853 / 3.0;
    return pow(2.0, -10.0 * x) * sin((x * 10.0 - 0.75) * c4) + 1.0;
}
// Each word wobbles elastically into place, growing from 60% with a rubber-band overshoot as it drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The elastic from word-blur-elastic-in and the drop from
    // word-blur-drop-in, both driven by the same per-word progress.
    // A wobble scale plus a translation, whose scale differs from
    // zoom-drop's monotonic settle-down (round 47) and
    // overshoot-drop's single overshoot (round 47) because it
    // wobbles several times. At w = 1 the scale is exactly 1.0
    // (easeOutElastic's guards make the endpoints exactly 0 and 1)
    // and the drop shift is exactly 0, so the word sits at its
    // rest size and rest place.
    let scale = 0.6 + 0.4 * ease_out_elastic(w);
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = vec2<f32>(0.5) + (uv + vec2<f32>(0.0, drop) - vec2<f32>(0.5)) / scale;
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
