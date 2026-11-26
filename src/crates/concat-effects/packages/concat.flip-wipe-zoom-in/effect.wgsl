struct Params { duration: f32 }

// The clip flips, wipes and zooms in, turning like a card as it reveals left to right and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    let scale = 0.5 + 0.5 * p;
    let coord = (flipped - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    // The wipe edge is read from the flipped x, so it stays attached
    // to the turning picture instead of fixed in frame space.
    let wipe = step(flipped.x, p);
    let fade = smoothstep(0.0, 1.0, t) * wipe;
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
