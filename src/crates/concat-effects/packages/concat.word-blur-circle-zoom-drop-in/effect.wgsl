struct Params { duration: f32 }

// easeOutCubic: 0 at x = 0, exactly 1 at x = 1, steep at the start
// and gentle at the landing.
fn ease_out_cubic(x: f32) -> f32 {
    return 1.0 - pow(1.0 - x, 3.0);
}
// Each word opens in a circle from the picture centre as it settles down from 150% size and drops in from above, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The circle from word-blur-circle-in, the zoom from
    // word-blur-zoom-in and the drop from word-blur-drop-in, all
    // driven by the same per-word progress. A radial mask plus a
    // scale plus a fall, the mask triple for round 58, waiting
    // since round 57, following the mask-first composition of
    // circle-spin-drop (round 51): the mask is checked on the
    // picture position, then the zoom+drop transform is applied to
    // the sample point. At w = 1 the radius is 0.75 - covering all
    // four corners at distance 0.7071, so the hard mask cuts no
    // corner - plus zoom scale exactly 1.0 and drop shift exactly
    // 0, so the word sits at its rest size and rest place.
    let radius = w * 0.75;
    let d = distance(uv, vec2<f32>(0.5));
    if (d > radius) {
        return vec4<f32>(0.0);
    }
    let scale = 1.5 - 0.5 * w;
    let drop = -(1.0 - ease_out_cubic(w)) * 1.0;
    let coord = vec2<f32>(0.5) + (uv + vec2<f32>(0.0, drop) - vec2<f32>(0.5)) / scale;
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
