struct Params { duration: f32 }

// The clip rolls, ripples and zooms out, its rings spreading as it turns a full circle and shrinks over its last half-second.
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
    // The pair's ripple is read from the TURNED coord, so the rings
    // stay attached to the turning picture instead of fixed in frame
    // space. The turned coord INCLUDES Roll's slide, so the ripple
    // rings are centred on the sliding picture, not on the frame
    // centre - the rings move with the picture. The ripple is added
    // to the turned offset, so the displacement follows the turning
    // picture (the same class as Twist Zoom's distance at round 133).
    let w = q * 0.03 * sin(20.0 * distance(turned, vec2<f32>(0.5)) - q * 25.1327412);
    let scale = 1.0 - 0.5 * q;
    let coord = (turned - vec2<f32>(0.5) + vec2<f32>(w, w)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
