struct Params { duration: f32 }

// The clip swings, wobbles and zooms in, rocking like a pendulum as it rocks and grows to full size over the first half-second.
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
    // The pair's rotation locals are renamed (wangle / wc / ws / wco
    // / wr) because `let` cannot redeclare the prefix turn's angle /
    // c / s / co / r in the same scope. The pair's `scale` is renamed
    // to `pscale` here because it collides with the prefix's `scale`.
    let wangle = (1.0 - p) * 0.3 * sin(t * 18.8495559);
    let pscale = 0.5 + 0.5 * p;
    // The wobble rotation is also taken in pixels, so the two turns
    // compose as rigid rotations, never a shear.
    let wc = (turned - vec2<f32>(0.5)) * frame.size;
    let ws = sin(wangle);
    let wco = cos(wangle);
    let wr = vec2<f32>(wc.x * wco - wc.y * ws, wc.x * ws + wc.y * wco) / pscale;
    let coord = wr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
