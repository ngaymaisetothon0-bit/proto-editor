struct Params { duration: f32 }

// The clip flips, flips and slides in, turning like a card as it un-mirrors and glides into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    // The pair's mirror is a mix toward 1 - x, a DIFFERENT mirror
    // from the prefix card flip (cos squeeze through the edge) -
    // composing them gives a card flip plus a horizontal mirror.
    let flip = 1.0 - p;
    let x = mix(flipped.x, 1.0 - flipped.x, flip);
    let coord = vec2<f32>(x + (1.0 - p) * 0.5, flipped.y);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
