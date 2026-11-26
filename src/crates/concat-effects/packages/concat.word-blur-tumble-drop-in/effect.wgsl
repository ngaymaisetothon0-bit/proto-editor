struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Each word tumbles into place, turning end over end as it drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The tumble from word-blur-tumble-in and the drop from
    // word-blur-drop-in, both driven by the same per-word progress.
    // Tumble's fall and drop's fall pull the same way: tumble_drop
    // is a POSITIVE quantity SUBTRACTED from the coord y, drop is a
    // NEGATIVE quantity ADDED - the round-68 sign rule (drop is
    // negative, so it is always ADDED, never subtracted), exactly
    // as the tumble-zoom-spin-drop quad does it. At w = 1 the
    // tumble angle is exactly 0 (cos exactly 1), tumble_drop is
    // exactly 0 and the drop shift is exactly 0, so the word sits
    // at its rest place.
    let angle = (1.0 - w) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumble_drop = (1.0 - w) * 0.5;
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, tumble_drop) + vec2<f32>(0.0, drop);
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
