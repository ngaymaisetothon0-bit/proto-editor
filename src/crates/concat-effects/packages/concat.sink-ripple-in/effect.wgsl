struct Params { duration: f32 }

// The clip sinks and ripples in, its rings settling as it settles down into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let d = uv - vec2<f32>(0.5);
    let dist = length(d);
    let dir = select(vec2<f32>(0.0), d / max(dist, 1e-4), dist > 1e-4);
    let rip = sin(dist * 25.0 - t * 6.2831853) * 0.02 * (1.0 - p);
    let coord = uv + dir * rip + vec2<f32>(0.0, -(1.0 - p) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
