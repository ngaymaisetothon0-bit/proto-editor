struct Params { duration: f32 }

// The clip rolls, flickers and zooms in, its brightness stuttering as it turns a full circle and grows to full size over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 6.2831853;
    let rscale = 0.9 + 0.1 * p;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / rscale;
    let turned = r / frame.size + vec2<f32>(0.5) + vec2<f32>((1.0 - p) * 1.0, 0.0);
    // The pair's zoom is a pure scale division of the turned offset,
    // and the flicker is a brightness stutter applied to the sampled
    // colour AFTER sampling - like Shimmer Spin's shimmer at round
    // 168 - so neither has a coord input of its own. The brightness
    // stutter is time-based (sin(t * 10pi)), like Shake Zoom's shift
    // oscillation at round 171 and Snap Zoom's overshoot at round 174.
    let bright = 1.0 + 0.3 * sin(t * 31.4159265) * (1.0 - t);
    let scale = 0.5 + 0.5 * p;
    let coord = (turned - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let col = out.rgb * bright;
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(col * fade, out.a * fade);
}
