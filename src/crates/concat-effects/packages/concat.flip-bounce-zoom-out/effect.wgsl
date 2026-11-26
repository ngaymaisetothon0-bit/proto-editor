struct Params { duration: f32 }

// The clip flips, bounces and zooms out, turning like a card as it bobs and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    // The shipped Bounce Zoom Out uses (0.0, -shift), inverted
    // relative to the triple convention - same class as the shipped
    // Rise Zoom Out fixed at round 129. An Out must mirror its In,
    // so the bob term keeps the In's +shift sign here.
    let shift = q * 0.5 * abs(sin(q * 9.42477796));
    let scale = 1.0 - 0.5 * q;
    let coord = (flipped - vec2<f32>(0.5) + vec2<f32>(0.0, shift)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
