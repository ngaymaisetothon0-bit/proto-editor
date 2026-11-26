struct Params { duration: f32 }

// The clip rolls, stretches and spins in, turning a full circle as it pulls tall and turns once over the first half-second.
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
    let sangle = (1.0 - p) * 6.2831853;
    let sy = 1.0 + 2.0 * (1.0 - p);
    let stretched = vec2<f32>(turned.x, 0.5 + (turned.y - 0.5) / sy);
    // The stretch-spin rotation is also taken in pixels, so the two
    // turns compose as rigid rotations, never a shear. Its locals
    // are renamed (sangle / sc / ss / sco / sr) because `let`
    // cannot redeclare the prefix turn's angle / c / s / co / r in
    // the same scope.
    let sc = (stretched - vec2<f32>(0.5)) * frame.size;
    let ss = sin(sangle);
    let sco = cos(sangle);
    let sr = vec2<f32>(sc.x * sco - sc.y * ss, sc.x * ss + sc.y * sco);
    let coord = sr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
