struct Params { duration: f32 }

// The clip tumbles, flickers and zooms out, turning end over end as its brightness stutters and it shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's zoom is a pure scale division of the tumbled offset,
    // and the flicker is a brightness stutter applied to the sampled
    // colour AFTER sampling - like Shimmer Spin's shimmer at round
    // 215 - so neither has a coord input of its own. The brightness
    // stutter is time-based (sin(q * 10pi)).
    let bright = 1.0 + 0.3 * sin(q * 31.4159265) * (1.0 - q);
    let scale = 1.0 - 0.5 * q;
    let coord = (tumbled - vec2<f32>(0.5)) / scale + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let col = out.rgb * bright;
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(col * fade, out.a * fade);
}
