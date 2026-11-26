struct Params { duration: f32 }

// The clip rolls, spirals and zooms out, winding twice as it turns a full circle and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 6.2831853;
    let rscale = 1.0 - 0.1 * q;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / rscale;
    let turned = r / frame.size + vec2<f32>(0.5) + vec2<f32>(q * 1.0, 0.0);
    // The pair's rotation is a second rigid turn with a scale
    // division (pr is divided by the pair's scale, while the
    // prefix's r is divided by rscale). Its rotation locals are
    // renamed (pangle/pc/ps/pco/pr) because the pair's own block
    // uses the same names as the prefix block.
    let pangle = q * 12.5663706;
    let scale = 1.0 - 0.5 * q;
    let pc = (turned - vec2<f32>(0.5)) * frame.size;
    let ps = sin(pangle);
    let pco = cos(pangle);
    let pr = vec2<f32>(pc.x * pco - pc.y * ps, pc.x * ps + pc.y * pco) / scale;
    let coord = pr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
