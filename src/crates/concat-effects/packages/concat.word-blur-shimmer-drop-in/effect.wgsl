struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Each word shimmers into place, its brightness rippling as it drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The shimmer from word-blur-shimmer-in and the drop from
    // word-blur-drop-in, both driven by the same per-word progress.
    // A brightness plus a translation, whose second motion differs
    // from round 30's shimmer-zoom scale. At w = 1 the shimmer is
    // exactly 1.0 - the decaying form, not the broken
    // 0.75 + 0.25*sin(4pi*t) of the old Shimmer In - and the drop
    // shift is exactly 0, so the word sits at its true brightness
    // and rest place.
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = uv + vec2<f32>(0.0, drop);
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
    let shimmer = 1.0 + 0.25 * sin(w * 12.5663706) * (1.0 - w);
    return vec4<f32>(c.rgb * shimmer * w, c.a * w);
}
