struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Rotate a point around the picture centre by `angle` radians,
// in pixels so a wide frame turns rigidly rather than shearing.
fn swing_coord(uv: vec2<f32>, angle: f32) -> vec2<f32> {
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r2 = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co);
    return r2 / frame.size + vec2<f32>(0.5);
}
// Each word swings into place like a pendulum rocking around the picture centre as it settles down from 150% size and drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The swing from word-blur-swing-in, the zoom from
    // word-blur-zoom-in and the drop from word-blur-drop-in, all
    // driven by the same per-word progress. A pendulum rock plus a
    // scale plus a fall, the third distinct channel family this
    // round (brightness + mask + rotation), distinct from
    // swing-zoom (round 39, rocking + scale) by the added fall,
    // and from swing-spin-drop (round 54, rocking + rotation +
    // fall) by the scale instead of the spin. At w = 1 the swing
    // angle is exactly 0 (the (1 - w) envelope dies), the zoom
    // scale is exactly 1.0 and the drop shift is exactly 0, so the
    // word sits at its rest orientation, rest size and rest place.
    let angle = (1.0 - w) * 0.5 * sin(w * 9.42477796);
    let scale = 1.5 - 0.5 * w;
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = swing_coord(vec2<f32>(0.5) + (uv + vec2<f32>(0.0, drop) - vec2<f32>(0.5)) / scale, angle);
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
