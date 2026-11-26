struct Params { duration: f32 }

// Each word blooms into place, its brightness rising from dark to full, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The bloom from word-blur-bloom-in's whole-clip source
    // (concat.bloom-in, read back today): bright = 0.2 + 0.8 *
    // p, coord = uv - a smooth dark-to-full brightness ramp,
    // the only one of its kind (flash is over-bright and runs
    // the other way, shimmer oscillates, flicker steps). The
    // eased whole-clip progress p is replaced by w directly
    // (shake precedent, round 80). The brightness is applied
    // AFTER the blur, exactly how flicker and flash apply
    // theirs (flicker-spin, round 32; flash-spin-drop, round
    // 76). At w = 1 the brightness is exactly 1.0, so the word
    // sits at its rest brightness.
    let bright = 0.2 + 0.8 * w;
    // No coordinate transform in this body (coord = uv) - the
    // coord rule: every shader sampling around `coord` must
    // define it (AGENTS.md, 2026-11-16).
    let coord = uv;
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
    return vec4<f32>(c.rgb * bright * w, c.a * w);
}
