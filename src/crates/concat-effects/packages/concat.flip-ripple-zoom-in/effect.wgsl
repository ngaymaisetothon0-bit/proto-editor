struct Params { duration: f32 }

// The clip flips, ripples and zooms in, its rings spreading as it grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    // The pair's ripple is read from the FLIPPED coord, so the rings
    // stay attached to the turning picture instead of fixed in frame
    // space. The ripple phase is rotation-invariant - a mirror about
    // the centre line keeps every point's radius, so the rings stay
    // concentric - but the ripple is still ADDED to the flipped
    // offset, so the displacement follows the turning picture (the
    // same class as Twist Zoom's distance at round 133).
    let w = (1.0 - p) * 0.03 * sin(20.0 * distance(flipped, vec2<f32>(0.5)) - t * 25.1327412);
    let scale = 0.5 + 0.5 * p;
    let coord = (flipped - vec2<f32>(0.5) + vec2<f32>(w, w)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
