struct Params { duration: f32 }

// The clip sinks, drops and zooms out, falling fast as it shrinks and settles off over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let scale = 1.0 - 0.5 * q;
    // The pair's fall term is written with the triple convention's sign
    // (-q^2, image falls down), not the shipped +q^2, so it adds to the
    // sink instead of cancelling it.
    let coord = (uv - vec2<f32>(0.5)) / scale + vec2<f32>(0.5) + vec2<f32>(0.0, -q * q * 0.5 - q * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
