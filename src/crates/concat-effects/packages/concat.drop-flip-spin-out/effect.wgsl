struct Params { duration: f32 }

// The clip drops, flips and spins out, turning around two axes at once while it falls off over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle_x = q * 1.5707963;
    let co_x = cos(angle_x);
    let sy = 0.5 + (uv.y - 0.5) / max(co_x, 0.08);
    let angle_z = q * 3.14159265;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (vec2<f32>(uv.x, sy) - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle_z);
    let co = cos(angle_z);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co);
    // The fall accelerates, unlike Sink Flip Spin Out's steady settle.
    let coord = r / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -q * q * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
