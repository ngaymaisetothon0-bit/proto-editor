struct Params { duration: f32 }

// The clip flips, orbits and zooms in, circling as it grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    // The pair's orbit shift is added to the FLIPPED offset, so the
    // circle turns the turning picture instead of the un-turned one
    // (the same class as Glitch Zoom round 178, whose shift is also
    // added to the turned offset inside the scale division). The
    // pair's radius `r` stays as shipped here - the Flip prefix
    // uses no `r` (the same trap class as Flip Zoom / Roll Zoom's
    // `sx` -> `psx` in Flip variants only, applied the other way).
    let r = 0.5 * (1.0 - p);
    let shift = r * vec2<f32>(cos(t * 12.5663706), sin(t * 12.5663706));
    let scale = 0.5 + 0.5 * p;
    let coord = (flipped - vec2<f32>(0.5) + shift) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
