struct Params { duration: f32 }

// The clip tumbles, glitches and zooms in, turning end over end as its picture slices sideways and it grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    // The pair's shift is added to the TUMBLED coord, so the glitch
    // slices move with the turning picture instead of fixed in frame
    // space. The shift's oscillation (sin(t * 12pi)) and gate
    // (step(0.5, fract(t * 7))) are time-based, not coord-based, so
    // no phase to read from the tumbled coord (unlike Wave Zoom's
    // wave phase, which reads tumbled.x, and Ripple Zoom's ripple,
    // which reads distance(tumbled, 0.5)).
    let shift = (1.0 - p) * 0.1 * sin(t * 37.6991118) * step(0.5, fract(t * 7.0));
    let scale = 0.5 + 0.5 * p;
    let coord = (tumbled - vec2<f32>(0.5) + vec2<f32>(shift, 0.0)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
