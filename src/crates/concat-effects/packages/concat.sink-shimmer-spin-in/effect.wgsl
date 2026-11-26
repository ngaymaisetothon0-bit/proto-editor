struct Params { duration: f32 }

// The clip sinks, shimmers and spins in, its brightness rippling as it turns once and settles down into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 6.2831853;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co);
    let coord = r / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -(1.0 - p) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    // Exactly 1.0 at t = 1, so the clip settles at its true brightness.
    let shimmer = 1.0 + 0.25 * sin(t * 12.5663706) * (1.0 - t);
    let col = out.rgb * shimmer;
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(col * fade, out.a * fade);
}
