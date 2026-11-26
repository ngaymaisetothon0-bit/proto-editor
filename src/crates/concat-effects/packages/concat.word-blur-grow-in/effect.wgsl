struct Params { duration: f32 }

// Each word grows into place, rising from a speck to full size, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The grow from word-blur-grow-in's whole-clip source
    // (concat.grow-in, read back today): scale = 0.1 + 0.9 * p,
    // coord = (uv - 0.5) / scale + 0.5 - a scale from a speck
    // (0.1) to full size (1.0), the opposite direction from
    // zoom (1.5 down to 1.0). The eased whole-clip progress p
    // is replaced by w directly (shake precedent, round 80).
    // NOTE: the round-88 survey's distinctness paragraph also
    // claims an easing difference vs pop - the built form is
    // LINEAR (0.1 + 0.9 * w, exactly as the survey's per-word
    // form line specifies), so grow differs from pop by
    // amplitude ALONE (0.1 vs 0.6 start, a 0.5 gap - exactly
    // the shrink/zoom gap the round-72 precedent accepts).
    // At w = 1 the scale is exactly 1.0, so the word sits at
    // its rest size.
    let scale = 0.1 + 0.9 * w;
    let coord = (uv - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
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
