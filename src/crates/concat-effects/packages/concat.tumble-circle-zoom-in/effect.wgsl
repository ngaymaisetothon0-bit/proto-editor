struct Params { duration: f32 }

// The clip tumbles, circles and zooms in, turning end over end as it opens from a dot and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    // The pair's mask is computed from the TUMBLED coord, so the
    // circle opens on the turning picture instead of the un-turned
    // one (round-132 finding). The pair's `scale` stays as shipped
    // here - the Tumble prefix uses no `scale`. The pair has no
    // shift term, so Tumble's drop cannot be cancelled (the
    // round-108 Rise-Zoom trap does not apply here).
    let radius = 0.05 + 0.75 * p;
    let scale = 0.5 + 0.5 * p;
    let coord = (tumbled - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let m = 1.0 - smoothstep(radius - 0.05, radius, distance(tumbled, vec2<f32>(0.5)));
    let fade = smoothstep(0.0, 1.0, t) * m;
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
