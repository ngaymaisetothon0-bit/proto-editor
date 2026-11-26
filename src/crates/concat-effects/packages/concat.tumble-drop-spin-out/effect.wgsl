struct Params { duration: f32 }

// The clip tumbles, drops and spins out, turning end over end as it falls away and turns once over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    let dangle = q * 6.2831853;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let dc = (tumbled - vec2<f32>(0.5)) * frame.size;
    let ds = sin(dangle);
    let dco = cos(dangle);
    let dr = vec2<f32>(dc.x * dco - dc.y * ds, dc.x * ds + dc.y * dco);
    // EXIT-SIGN FIX #15 (round 230): the shipped Drop Spin Out used
    // +q * 0.5, opposite to its In's -(1-p) * 0.5. The triple
    // convention mirrors the In, so this Out falls with -q * 0.5.
    // (First use of Drop Spin as a triple; same convention as FIX #13/#14.)
    let coord = dr / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -q * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
