struct Params { duration: f32 }

// The clip tumbles, spirals and slides out, turning end over end as it winds and glides away over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    let vangle = q * 6.2831853;
    let scale = 1.0 - 0.5 * q;
    // The spiral-slide rotation is taken in pixels, so a frame
    // wider than it is tall turns rigidly rather than shearing.
    // Its locals are renamed (vangle / vc / vs / vco / vr) because
    // `let` cannot redeclare Tumble's angle / co in the same scope.
    let vc = (tumbled - vec2<f32>(0.5)) * frame.size;
    let vs = sin(vangle);
    let vco = cos(vangle);
    let vr = vec2<f32>(vc.x * vco - vc.y * vs, vc.x * vs + vc.y * vco) / scale;
    let coord = vr / frame.size + vec2<f32>(0.5) + vec2<f32>(q * 0.5, 0.0);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
