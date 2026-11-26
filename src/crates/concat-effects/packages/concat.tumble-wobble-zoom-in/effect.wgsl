struct Params { duration: f32 }

// The clip tumbles, wobbles and zooms in, turning end over end as it rocks and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    // The pair's rotation locals are renamed (wangle / wco) because
    // `let` cannot redeclare Tumble's angle / co in the same scope;
    // the pair's c / s / r stay as shipped (Tumble uses none of
    // them), and the pair's `scale` stays as shipped (Tumble uses
    // no `scale`).
    let wangle = (1.0 - p) * 0.3 * sin(t * 18.8495559);
    let scale = 0.5 + 0.5 * p;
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
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
