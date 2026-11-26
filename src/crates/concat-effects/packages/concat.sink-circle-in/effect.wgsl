struct Params { duration: f32 }

// The clip sinks and circles in, its round mask opening as it settles down into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let radius = 0.05 + 0.75 * p;
    let dist = length(uv - vec2<f32>(0.5));
    let m = 1.0 - smoothstep(radius - 0.05, radius, dist);
    let coord = uv + vec2<f32>(0.0, -(1.0 - p) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade * m, out.a * fade * m);
}
