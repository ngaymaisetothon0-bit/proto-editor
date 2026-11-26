struct Params { duration: f32 }

// The clip drops and orbits out, circling the centre as it shrinks to a speck and falls off over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 6.2831853;
    let radius = q * 0.3;
    let scale = 1.0 - 0.5 * q;
    let offset = vec2<f32>(cos(angle), sin(angle)) * radius;
    // The fall accelerates, unlike Sink Orbit Out's steady settle.
    let coord = (uv - vec2<f32>(0.5) - offset) / scale + vec2<f32>(0.5) + vec2<f32>(0.0, -q * q * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
