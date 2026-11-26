struct Params { duration: f32 }

// The clip tumbles, sinks and wobbles out, turning end over end as it rocks side to side and shrinks to a speck and settles off over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    let dangle = q * 0.3 * sin(q * 18.8495559);
    let scale = 1.0 - 0.2 * q;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let dc = cos(dangle);
    let ds = sin(dangle);
    let dco = (tumbled - vec2<f32>(0.5)) * frame.size;
    let dr = vec2<f32>(dc * dco.x - ds * dco.y, ds * dco.x + dc * dco.y) / scale;
    let coord = dr / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -q * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
