struct Params { duration: f32 }

// Each word opens in a circle from the picture centre, while sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The circle-blur-in formula: a radius growing to 0.75 of the
    // frame, hiding everything outside it. At w = 1 the radius is
    // 0.75, and the four corners all sit at distance 0.7071 from the
    // centre, so the whole frame is visible.
    let radius = w * 0.75;
    let d = distance(uv, vec2<f32>(0.5));
    if (d > radius) {
        return vec4<f32>(0.0);
    }
    let coord = uv;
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
