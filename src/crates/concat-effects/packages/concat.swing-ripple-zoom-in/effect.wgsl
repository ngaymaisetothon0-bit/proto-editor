struct Params { duration: f32 }

// The clip swings, ripples and zooms in, rocking as its rings spread and it grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    // Pendulum: rocks back and forth, amplitude dying away as p -> 1.
    let angle = (1.0 - p) * 0.5 * cos(t * 9.42477796);
    let scale = 0.9 + 0.1 * p;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / scale;
    let turned = r / frame.size + vec2<f32>(0.5);
    // The pair's ripple is read from the TURNED coord, so the rings
    // stay attached to the turning picture instead of fixed in frame
    // space. The ripple phase is rotation-invariant - a rigid turn
    // about the centre keeps every point's radius, so the rings stay
    // concentric - but the ripple is still ADDED to the turned
    // offset, so the displacement follows the turning picture (the
    // same class as Twist Zoom's distance at round 133).
    let w = (1.0 - p) * 0.03 * sin(20.0 * distance(turned, vec2<f32>(0.5)) - t * 25.1327412);
    let pscale = 0.5 + 0.5 * p;
    let coord = (turned - vec2<f32>(0.5) + vec2<f32>(w, w)) / pscale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
