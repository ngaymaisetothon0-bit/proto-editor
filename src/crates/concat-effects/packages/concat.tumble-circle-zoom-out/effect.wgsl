struct Params { duration: f32 }

// The clip tumbles, circles and zooms out, turning end over end as it closes to a dot and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's mask is computed from the TUMBLED coord, so the
    // circle closes on the turning picture instead of the un-turned
    // one (round-132 finding). The pair's `scale` stays as shipped
    // here - the Tumble prefix uses no `scale`. The pair has no
    // shift term, so Tumble's drop cannot be cancelled (the
    // round-108 Rise-Zoom trap does not apply here).
    let radius = 0.80 - 0.75 * q;
    let scale = 1.0 - 0.5 * q;
    let coord = (tumbled - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let m = 1.0 - smoothstep(radius - 0.05, radius, distance(tumbled, vec2<f32>(0.5)));
    let fade = (1.0 - smoothstep(0.0, 1.0, q)) * m;
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
