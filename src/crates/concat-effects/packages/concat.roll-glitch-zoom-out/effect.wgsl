struct Params { duration: f32 }

// The clip rolls, glitches and zooms out, its picture slicing sideways as it turns a full circle and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 6.2831853;
    let rscale = 1.0 - 0.1 * q;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / rscale;
    let turned = r / frame.size + vec2<f32>(0.5) + vec2<f32>(q * 1.0, 0.0);
    // The pair's shift is added to the TURNED coord, so the glitch
    // slices move with the turning picture instead of fixed in frame
    // space. The shift's oscillation (sin(q * 12pi)) and gate
    // (step(0.5, fract(q * 7))) are time-based, not coord-based, so
    // no phase to read from the turned coord (unlike Wave Zoom's
    // wave phase, which reads turned.x, and Ripple Zoom's ripple,
    // which reads distance(turned, 0.5)).
    let shift = q * 0.1 * sin(q * 37.6991118) * step(0.5, fract(q * 7.0));
    let scale = 1.0 - 0.5 * q;
    let coord = (turned - vec2<f32>(0.5) + vec2<f32>(shift, 0.0)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
