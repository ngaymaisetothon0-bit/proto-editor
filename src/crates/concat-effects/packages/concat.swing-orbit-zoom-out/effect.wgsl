struct Params { duration: f32 }

// The clip swings, orbits and zooms out, rocking as it circles and shrinks over its last half-second.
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
    // The pair's orbit shift is added to the TURNED offset, so the
    // circle turns the turning picture instead of the un-turned one
    // (the same class as Glitch Zoom round 178, whose shift is also
    // added to the turned offset inside the scale division). The
    // pair's radius `r` is renamed to `prad` here because it
    // collides with the prefix's vec2 `r` (the same trap class as
    // Flip Zoom / Roll Zoom's `sx` -> `psx` in Flip variants only).
    let prad = 0.5 * q;
    let shift = prad * vec2<f32>(cos(q * 12.5663706), sin(q * 12.5663706));
    let pscale = 1.0 - 0.5 * q;
    let coord = (turned - vec2<f32>(0.5) + shift) / pscale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
