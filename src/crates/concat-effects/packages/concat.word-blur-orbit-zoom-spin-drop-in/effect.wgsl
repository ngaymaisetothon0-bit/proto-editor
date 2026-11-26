struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Rotate a point around the picture centre by `angle` radians.
fn spin_coord(uv: vec2<f32>, angle: f32) -> vec2<f32> {
    let ca = cos(angle);
    let sa = sin(angle);
    let d = uv - vec2<f32>(0.5);
    return vec2<f32>(d.x * ca - d.y * sa, d.x * sa + d.y * ca) + vec2<f32>(0.5);
}
// Each word orbits into place, circling around its own rest centre for one full turn as it settles down from 150% size, turns a quarter turn and drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The orbit from word-blur-orbit-in, the zoom from
    // word-blur-zoom-in, the spin from word-blur-spin-in and the
    // drop from word-blur-drop-in, all driven by the same per-word
    // progress. The orbit-zoom-spin triple of round 70 plus the drop
    // shift summed with the orbit offset inside, exactly as
    // wave-zoom-drop sums ripple + drop (round 51) - the quad rule
    // of round 65. At w = 1 the orbit angle is exactly 0 and the
    // radius is exactly 0 (offset exactly (0, 0)), the drop shift
    // is exactly 0 (easeOutCubic(1) = 1), the zoom scale is exactly
    // 1.0 and the spin angle is exactly 0, so the word sits at its
    // rest place, rest size and rest orientation.
    // NOTE: this body's orbit angle is named `angle` and the spin
    // angle is named `spin_angle` - the two angles are different
    // motions and must not share a name.
    let angle = (1.0 - ease_out_cubic(w)) * 6.2831853;
    let radius = (1.0 - w) * 0.3;
    let offset = vec2<f32>(cos(angle), sin(angle)) * radius;
    let scale = 1.5 - 0.5 * w;
    let spin_angle = -(1.0 - w) * 1.5707963;
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = spin_coord(vec2<f32>(0.5) + (uv + offset + vec2<f32>(0.0, drop) - vec2<f32>(0.5)) / scale, spin_angle);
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
