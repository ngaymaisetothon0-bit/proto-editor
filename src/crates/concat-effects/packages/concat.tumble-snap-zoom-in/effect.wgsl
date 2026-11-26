struct Params { duration: f32 }

// The clip tumbles, snaps and zooms in, turning end over end as it overshoots once and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    // The pair's zoom divides the TUMBLED offset by its scale, so
    // the snap stays attached to the turning picture instead of
    // fixed in frame space; the overshoot is time-based, like
    // Shake Zoom's oscillation at round 171, so it has no phase
    // to read from the turned coord.
    let scale = 0.5 + 0.5 * p + 0.15 * sin(t * 18.8495559) * (1.0 - p) * (1.0 - p);
    let coord = (tumbled - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
