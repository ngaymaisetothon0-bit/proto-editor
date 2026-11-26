struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Each word orbits into place, circling around its own rest centre for one full turn as it settles down from 150% size, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The orbit from word-blur-orbit-in and the zoom from
    // word-blur-zoom-in, both driven by the same per-word
    // progress. Orbit-zoom-spin (round 70) minus the spin: the
    // orbit offset goes inside the zoom division. A revolution
    // plus a scale - orbit revolves the word but does not turn
    // it (round 69), so orbit-zoom stays one motion of each
    // kind, like orbit-spin in round 74. At w = 1 the orbit
    // angle is exactly 0 and the radius is exactly 0 (offset
    // exactly (0, 0)) and the zoom scale is exactly 1.0, so the
    // word sits at its rest place and rest size.
    let angle = (1.0 - ease_out_cubic(w)) * 6.2831853;
    let radius = (1.0 - w) * 0.3;
    let offset = vec2<f32>(cos(angle), sin(angle)) * radius;
    let scale = 1.5 - 0.5 * w;
    let coord = vec2<f32>(0.5) + (uv + offset - vec2<f32>(0.5)) / scale;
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
