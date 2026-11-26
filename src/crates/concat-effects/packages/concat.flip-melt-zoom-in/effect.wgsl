struct Params { duration: f32 }

// The clip flips, melts and zooms in, sagging as it grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    // The pair's sag squeezes the FLIPPED y, so it stays attached
    // to the turning picture instead of fixed in frame space; the
    // sag sits INSIDE the pair's scale division, exactly as the
    // shipped pair does. The sag is on Y, the opposite axis from
    // the Flip prefix's X-squeeze - two axes, no interference
    // (the same class as Flip Spin round 169).
    let sy = 1.0 + 2.0 * (1.0 - p);
    let scale = 0.5 + 0.5 * p;
    let coord = (vec2<f32>(flipped.x, 0.5 + (flipped.y - 0.5) / sy) - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
