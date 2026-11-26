struct Params { duration: f32 }

// The clip sinks and rolls in, its turn settling as it settles down into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let ang = (1.0 - p) * 0.5;
    let c = cos(ang);
    let s = sin(ang);
    let rel = (uv - vec2<f32>(0.5)) * frame.size;
    let rot = vec2<f32>(c * rel.x - s * rel.y, s * rel.x + c * rel.y);
    let coord = rot / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -(1.0 - p) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
