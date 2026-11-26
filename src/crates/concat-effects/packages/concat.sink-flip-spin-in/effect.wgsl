struct Params { duration: f32 }

// The clip sinks, flips and spins in, turning around two axes at once while it settles down into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle_x = (1.0 - p) * 1.5707963;
    let co_x = cos(angle_x);
    let sy = 0.5 + (uv.y - 0.5) / max(co_x, 0.08);
    let angle_z = (1.0 - p) * 3.14159265;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (vec2<f32>(uv.x, sy) - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle_z);
    let co = cos(angle_z);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co);
    let coord = r / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -(1.0 - p) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
