struct Params { duration: f32 }

// Each word stretches into place, pulling up from three times its height as it settles down from 150% size, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The stretch from word-blur-stretch-in and the zoom from
    // word-blur-zoom-in, both driven by the same per-word
    // progress. The melt-zoom-spin shape (round 62) minus the
    // spin and minus the sag: the zoom wraps the squash alone.
    // A one-axis squash is a SHAPE change like flip's, not a
    // size change (round 79 ruling), so this is NOT two scales
    // - melt-zoom (round 25) exists on exactly this reasoning.
    // At w = 1 sy is exactly 1.0 and the scale is exactly 1.0,
    // so the word sits at its rest shape and rest size.
    let sy = 1.0 + 2.0 * (1.0 - w);
    let scale = 1.5 - 0.5 * w;
    let coord = vec2<f32>(0.5) + (vec2<f32>(uv.x, 0.5 + (uv.y - 0.5) / sy) - vec2<f32>(0.5)) / scale;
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
