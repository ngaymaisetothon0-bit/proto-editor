struct Params { duration: f32 }

// The clip swings, tumbles and zooms in, rocking like a pendulum as it turns end over end and grows to full size over the first half-second.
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
    // The pair's `scale` is renamed to `pscale` here because it
    // collides with the prefix's `scale`; `angle_x` / `co_x` /
    // `sy` are fresh (word-boundary distinct from the prefix's
    // `angle` / `co`).
    let angle_x = (1.0 - p) * 1.5707963;
    let co_x = cos(angle_x);
    let sy = 0.5 + (turned.y - 0.5) / max(co_x, 0.08);
    let pscale = 0.5 + 0.5 * p;
    let coord = (vec2<f32>(turned.x, sy) - vec2<f32>(0.5)) / pscale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
