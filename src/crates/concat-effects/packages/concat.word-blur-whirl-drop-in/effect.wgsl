struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Rotate a point around the picture centre by `angle` radians and
// divide by `scale`, in pixels so a wide frame turns rigidly rather
// than shearing.
fn whirl_coord(uv: vec2<f32>, angle: f32, scale: f32) -> vec2<f32> {
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r2 = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / scale;
    return r2 / frame.size + vec2<f32>(0.5);
}
// Each word whirls into place, spinning twice as it grows from half size, while dropping in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The whirl from word-blur-whirl-in and the drop from
    // word-blur-drop-in, both driven by the same per-word progress.
    // The drop is added AFTER the whirl transform, not inside it -
    // a deliberate choice: the whirl angle sweeps a full 4pi, so
    // cos(angle) is +1 at w = 0, 0.5 and 1 but -1 at w = 0.25 and
    // 0.75; putting the drop inside whirl_coord would rotate the
    // fall direction four times and turn the fall into a bob.
    // Adding it after keeps the fall vertical in screen space
    // while the whirl turns in place - the same shape as melt's
    // sag, which the melt single adds AFTER its squash division.
    // At w = 1 the whirl angle is exactly 0 and the whirl scale is
    // exactly 1.0 (whirl_coord = uv) and the drop shift is exactly
    // 0, so the word sits at its rest place, rest size and rest
    // orientation.
    let angle = (1.0 - w) * 12.5663706;
    let scale = 0.5 + 0.5 * w;
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = whirl_coord(uv, angle, scale) + vec2<f32>(0.0, drop);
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
