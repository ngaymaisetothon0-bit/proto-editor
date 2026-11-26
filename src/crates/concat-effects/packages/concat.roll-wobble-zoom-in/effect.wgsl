struct Params { duration: f32 }

// The clip rolls, wobbles and zooms in, turning a full circle as it rocks and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 6.2831853;
    let rscale = 0.9 + 0.1 * p;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / rscale;
    let turned = r / frame.size + vec2<f32>(0.5) + vec2<f32>((1.0 - p) * 1.0, 0.0);
    let wangle = (1.0 - p) * 0.3 * sin(t * 18.8495559);
    let scale = 0.5 + 0.5 * p;
    // The wobble rotation is also taken in pixels, so the two turns
    // compose as rigid rotations, never a shear. Its locals are
    // renamed (wc / ws / wco / wr) because `let` cannot redeclare
    // the prefix turn's c / s / co / r in the same scope.
    let wc = (turned - vec2<f32>(0.5)) * frame.size;
    let ws = sin(wangle);
    let wco = cos(wangle);
    let wr = vec2<f32>(wc.x * wco - wc.y * ws, wc.x * ws + wc.y * wco) / scale;
    let coord = wr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
