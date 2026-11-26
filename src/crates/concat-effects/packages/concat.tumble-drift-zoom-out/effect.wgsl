struct Params { duration: f32 }

// The clip tumbles, drifts and zooms out, turning end over end as it glides diagonally and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // EXIT-SIGN FIX #12 (same class as the Rise Zoom Out case,
    // round 129, and the Drift Zoom Out fix at round 143, FIX
    // #5): the shipped Drift Zoom Out uses
    // q * vec2(0.5, 0.3), ending at (+0.5, +0.3), while its In
    // starts at (-0.5, -0.3). An Out must mirror its In, so the
    // drift ends at (-0.5, -0.3) here. Magnitude and easing are
    // unchanged; the sign only sets the drift direction.
    let shift = q * vec2<f32>(-0.5, -0.3);
    let scale = 1.0 - 0.5 * q;
    let coord = (tumbled - vec2<f32>(0.5) + shift) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
