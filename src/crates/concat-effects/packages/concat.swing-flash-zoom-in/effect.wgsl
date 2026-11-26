struct Params { duration: f32 }

// The clip swings, flashes and zooms in, rocking like a pendulum as it bursts bright and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    // Pendulum: rocks back and forth, amplitude dying away as p -> 1.
    let angle = (1.0 - p) * 0.5 * cos(t * 9.42477796);
    let scale = 0.9 + 0.1 * p;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / scale;
    let turned = r / frame.size + vec2<f32>(0.5);
    // The pair's flash is a pure term, applied to the sampled colour
    // AFTER sampling (Shimmer Spin round 168 / Flicker Zoom round 176
    // class) - it needs no coord at all. The pair's `scale` is renamed
    // to `pscale` here because it collides with the prefix's `scale`.
    let bright = 1.0 + 2.0 * (1.0 - p) * exp(-t * 10.0);
    let pscale = 0.5 + 0.5 * p;
    let coord = (turned - vec2<f32>(0.5)) / pscale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let col = out.rgb * bright;
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(col * fade, out.a * fade);
}
