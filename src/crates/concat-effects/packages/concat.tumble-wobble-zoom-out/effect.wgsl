struct Params { duration: f32 }

// The clip tumbles, wobbles and zooms out, turning end over end as it rocks and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's rotation locals are renamed (wangle / wco) because
    // `let` cannot redeclare Tumble's angle / co in the same scope;
    // the pair's c / s / r stay as shipped (Tumble uses none of
    // them), and the pair's `scale` stays as shipped (Tumble uses
    // no `scale`).
    let wangle = q * 0.3 * sin(q * 18.8495559);
    let scale = 1.0 - 0.5 * q;
    // The wobble rotation is taken in pixels, so a frame wider than
    // it is tall turns rigidly rather than shearing.
    let c = (tumbled - vec2<f32>(0.5)) * frame.size;
    let s = sin(wangle);
    let wco = cos(wangle);
    let wr = vec2<f32>(c.x * wco - c.y * s, c.x * s + c.y * wco) / scale;
    let coord = wr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
