struct Params { duration: f32 }

// The clip tumbles, spirals and slides in, turning end over end as it unwinds and glides into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    let vangle = (1.0 - p) * 6.2831853;
    let scale = 0.5 + 0.5 * p;
    // The spiral-slide rotation is taken in pixels, so a frame
    // wider than it is tall turns rigidly rather than shearing.
    // Its locals are renamed (vangle / vc / vs / vco / vr) because
    // `let` cannot redeclare Tumble's angle / co in the same scope.
    let vc = (tumbled - vec2<f32>(0.5)) * frame.size;
    let vs = sin(vangle);
    let vco = cos(vangle);
    let vr = vec2<f32>(vc.x * vco - vc.y * vs, vc.x * vs + vc.y * vco) / scale;
    let coord = vr / frame.size + vec2<f32>(0.5) + vec2<f32>((1.0 - p) * 0.5, 0.0);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
