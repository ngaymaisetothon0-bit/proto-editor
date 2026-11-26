struct Params { duration: f32 }

// The clip tumbles, melts and zooms out, turning end over end as it sags and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's sag squeezes the TUMBLED y, so it stays attached
    // to the turning picture instead of fixed in frame space; the
    // sag sits INSIDE the pair's scale division, exactly as the
    // shipped pair does. The pair's sag factor is renamed to psy
    // here: the Tumble prefix already uses `sy` for its flipped
    // coord, and WGSL `let` cannot be redeclared in one scope
    // (direction rule (c), the same class as Tumble Zoom round
    // 190, Stretch Spin round 193, Melt Slide round 204 and
    // Flip Spin round 216).
    let psy = 1.0 + 2.0 * q;
    let scale = 1.0 - 0.5 * q;
    let coord = (vec2<f32>(tumbled.x, 0.5 + (tumbled.y - 0.5) / psy) - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
