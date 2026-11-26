struct Params { duration: f32 }

// The clip rolls, shimmers and spins in, turning two full circles as its brightness ripples over the first half-second.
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
    // The pair's rotation is a second rigid turn with NO scale division:
    // pr is not divided by any scale, while the prefix's r is divided
    // by rscale. Its locals are renamed (pangle/pc/ps/pco/pr) so they
    // cannot collide with the prefix block's angle/c/s/co/r.
    let pangle = (1.0 - p) * 6.2831853;
    let pc = (turned - vec2<f32>(0.5)) * frame.size;
    let ps = sin(pangle);
    let pco = cos(pangle);
    let pr = vec2<f32>(pc.x * pco - pc.y * ps, pc.x * ps + pc.y * pco);
    let coord = pr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    // Exactly 1.0 at t = 1, so the clip settles at its true brightness.
    let shimmer = 1.0 + 0.25 * sin(t * 12.5663706) * (1.0 - t);
    let col = out.rgb * shimmer;
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(col * fade, out.a * fade);
}
