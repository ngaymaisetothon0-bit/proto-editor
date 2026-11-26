struct Params { duration: f32 }

// The clip tumbles, orbits and zooms out, turning end over end as it circles and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's orbit shift is added to the TUMBLED offset, so the
    // circle turns the turning picture instead of the un-turned one
    // (the same class as Glitch Zoom round 178, whose shift is also
    // added to the turned offset inside the scale division). The
    // pair's radius `r` stays as shipped here - the Tumble prefix
    // uses no `r` (the same trap class as Flip Zoom / Roll Zoom's
    // `sx` -> `psx` in Flip variants only, applied the other way).
    let r = 0.5 * q;
    let shift = r * vec2<f32>(cos(q * 12.5663706), sin(q * 12.5663706));
    let scale = 1.0 - 0.5 * q;
    let coord = (tumbled - vec2<f32>(0.5) + shift) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
