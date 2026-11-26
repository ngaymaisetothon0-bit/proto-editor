struct Params { duration: f32 }

// The clip tumbles, ripples and zooms out, turning end over end as its rings spread and it shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's ripple is read from the TUMBLED coord, so the rings
    // stay attached to the turning picture instead of fixed in frame
    // space. The ripple phase is rotation-invariant - a rigid turn
    // about the centre keeps every point's radius, so the rings stay
    // concentric - but the ripple is still ADDED to the tumbled
    // offset, so the displacement follows the turning picture (the
    // same class as Twist Zoom's distance at round 133).
    let w = q * 0.03 * sin(20.0 * distance(tumbled, vec2<f32>(0.5)) - q * 25.1327412);
    let scale = 1.0 - 0.5 * q;
    let coord = (tumbled - vec2<f32>(0.5) + vec2<f32>(w, w)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
