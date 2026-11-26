struct Params { duration: f32 }

// The clip tumbles, spins and slides out, turning end over end as it turns once and glides to the right over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's own turn is a rigid rotation (no scale): its
    // locals are renamed pangle / pc / ps / pco / pr so they
    // cannot collide with the prefix's angle / co.
    let pangle = q * 6.2831853;
    // EXIT-SIGN FIX #10 (round 166): the shipped Spin Slide Out used
    // shift = q * 0.5, opposite to its In's -(1-p) * 0.5. The
    // triple convention mirrors the In, so this Out keeps the
    // In's negative sign. (The pair has no scale terms at all.)
    let shift = -q * 0.5;
    let pc = (tumbled - vec2<f32>(0.5)) * frame.size;
    let ps = sin(pangle);
    let pco = cos(pangle);
    let pr = vec2<f32>(pc.x * pco - pc.y * ps, pc.x * ps + pc.y * pco);
    let coord = pr / frame.size + vec2<f32>(0.5) + vec2<f32>(shift, 0.0);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
