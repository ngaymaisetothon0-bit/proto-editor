struct Params { duration: f32 }

// The clip tumbles, bounces and slides out, turning end over end as it hops sideways away over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    let bounce = abs(sin(q * 12.5663706));
    // EXIT-SIGN FIX (round 160): the shipped Bounce Slide Out used
    // +q * 0.5 * bounce for the y-shift, opposite to its In's
    // -(1-p) * 0.5 * bounce. The triple convention mirrors the In,
    // so this Out keeps the In's negative sign.
    let shift = vec2<f32>(q * 0.5, -q * 0.5 * bounce);
    let coord = tumbled + shift;
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
