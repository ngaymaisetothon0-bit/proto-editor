struct Params { duration: f32 }

// The clip tumbles, shakes and zooms in, turning end over end as it rattles and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    // The pair's shake is added to the TUMBLED coord, so it stays
    // attached to the turning picture instead of fixed in frame
    // space; the shift sits INSIDE the pair's scale division,
    // exactly as the shipped pair does.
    let shift = (1.0 - p) * 0.05 * sin(t * 31.4159265);
    let scale = 0.5 + 0.5 * p;
    let coord = (tumbled - vec2<f32>(0.5) + vec2<f32>(shift, 0.0)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
