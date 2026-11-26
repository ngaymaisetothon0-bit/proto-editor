struct Params { duration: f32 }

// The clip sinks, bounces and slides in, hopping sideways into place and settling down over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let bounce = abs(sin(t * 12.5663706));
    let shift = vec2<f32>((1.0 - p) * 0.5, -(1.0 - p) * 0.5 - (1.0 - p) * 0.5 * bounce);
    let coord = uv + shift;
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
