struct Params { duration: f32 }

// The clip swings, twists and zooms out, rocking like a pendulum as it wrings from the centre and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    // Pendulum: rocks back and forth, amplitude growing as q -> 1.
    let angle = q * 0.5 * cos(q * 9.42477796);
    let scale = 1.0 - 0.1 * q;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / scale;
    let turned = r / frame.size + vec2<f32>(0.5);
    // The pair's twist distance is read from the TURNED coord, so the
    // wringing is centred on the turning picture (round-133 finding).
    // The pair's rotation locals are renamed `tangle` / `tc` / `ts` /
    // `tco` / `tr` (round-133 precedent) because they collide with the
    // prefix block's `angle` / `c` / `s` / `co` / `r`; the pair's
    // `scale` is renamed to `pscale` because it collides with the
    // prefix's `scale`.
    let d = distance(turned, vec2<f32>(0.5));
    let tangle = q * 6.2831853 * (1.0 - d);
    let pscale = 1.0 - 0.5 * q;
    let tc = (turned - vec2<f32>(0.5)) * frame.size;
    let ts = sin(tangle);
    let tco = cos(tangle);
    let tr = vec2<f32>(tc.x * tco - tc.y * ts, tc.x * ts + tc.y * tco) / pscale;
    let coord = tr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
