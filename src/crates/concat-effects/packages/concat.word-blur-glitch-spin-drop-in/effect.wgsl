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
// Each word glitches sideways in a binary jump as it spins in from -90 degrees and drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The glitch from word-blur-glitch-in, the spin from
    // word-blur-spin-in and the drop from word-blur-drop-in, all
    // driven by the same per-word progress. A binary horizontal
    // jump plus a rotation plus a fall, the third distinct channel
    // family this round (smooth displacement + scale + binary
    // jump), distinct from flicker-spin (round 32, binary
    // brightness + spin) because glitch is a binary translation,
    // and from glitch-zoom (round 32) and glitch-drop (round 43)
    // because this adds spin to the glitch+drop pair. At w = 1 the
    // glitch shift is exactly 0, the spin angle is 0 and the drop
    // shift is exactly 0, so the word sits at its rest place and
    // rest orientation.
    let glitch = (1.0 - w) * 0.1 * step(0.5, fract(sin(w * 30.0) * 43758.5453));
    let spin = -(1.0 - w) * 1.5707963;
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = spin_coord(uv + vec2<f32>(glitch, drop), spin);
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
