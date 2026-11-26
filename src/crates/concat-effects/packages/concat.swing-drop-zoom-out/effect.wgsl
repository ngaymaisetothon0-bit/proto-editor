struct Params { duration: f32 }

// The clip swings, drops and zooms out, rocking as it falls fast and shrinks over its last half-second.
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
    let e = q * q;
    let pscale = 1.0 - 0.5 * e;
    // EXIT-SIGN FIX #13 (round 228): the shipped Drop Zoom Out used
    // +q^2 * 0.5, opposite to its In's -(1-d) * 0.5. The triple
    // convention mirrors the In, so this Out falls with -e * 0.5
    // (e = q^2). (Round-131 precedent, same fix, older wording.)
    let coord = (turned - vec2<f32>(0.5)) / pscale + vec2<f32>(0.5) + vec2<f32>(0.0, -e * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
