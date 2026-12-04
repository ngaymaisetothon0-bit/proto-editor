struct Params { duration: f32 }

// The clip swings, rises and wobbles in, rocking as it wobbles side to side and grows to full size while it floats up into place over the first half-second.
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
    // The pair's rotation is a second rigid turn with a scale
    // division (pr is divided by the pair's pscale, while the
    // prefix's r is divided by scale). Its rotation locals are
    // renamed (pangle/pc/ps/pco/pr) because the pair's own block
    // uses the same names as the prefix block.
    let pangle = (1.0 - p) * 0.3 * sin(t * 18.8495559);
    let pscale = 0.8 + 0.2 * p;
    let pc = (turned - vec2<f32>(0.5)) * frame.size;
    let ps = sin(pangle);
    let pco = cos(pangle);
    let pr = vec2<f32>(pc.x * pco - pc.y * ps, pc.x * ps + pc.y * pco) / pscale;
    let coord = pr / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, (1.0 - p) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
