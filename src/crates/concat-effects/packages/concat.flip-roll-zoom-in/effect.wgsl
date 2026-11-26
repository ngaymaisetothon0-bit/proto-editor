struct Params { duration: f32 }

// The clip flips, rolls and zooms in, turning sideways twice as it grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    // The pair's roll squeezes the FLIPPED x, so it stays attached
    // to the turning picture instead of fixed in frame space; the
    // roll sits INSIDE the pair's scale division, exactly as the
    // shipped pair does. The pair's squeeze factor is renamed to
    // psx here: the Flip prefix already uses `sx` for its flipped
    // coord, and WGSL `let` cannot be redeclared in one scope
    // (the same trap as Flip Zoom round 170 and Stretch Slide
    // round 151).
    let angle_y = (1.0 - p) * 1.5707963;
    let psx = max(cos(angle_y), 0.08);
    let scale = 0.5 + 0.5 * p;
    let coord = (vec2<f32>(0.5 + (flipped.x - 0.5) / psx, flipped.y) - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
