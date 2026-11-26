struct Params { duration: f32 }

// The clip rolls, flickers and zooms out, its brightness stuttering as it turns a full circle and shrinks over its last half-second.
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
    // The pair's zoom is a pure scale division of the turned offset,
    // and the flicker is a brightness stutter applied to the sampled
    // colour AFTER sampling - like Shimmer Spin's shimmer at round
    // 168 - so neither has a coord input of its own. The brightness
    // stutter is time-based (sin(q * 10pi)), like Shake Zoom's shift
    // oscillation at round 171 and Snap Zoom's overshoot at round 174.
    let bright = 1.0 + 0.3 * sin(q * 31.4159265) * (1.0 - q);
    let scale = 1.0 - 0.5 * q;
    let coord = (turned - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let col = out.rgb * bright;
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(col * fade, out.a * fade);
}
