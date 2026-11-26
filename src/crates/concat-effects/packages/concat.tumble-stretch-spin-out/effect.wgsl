struct Params { duration: f32 }

// The clip tumbles, stretches and spins out, turning end over end as it pulls tall and turns once over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's rotation locals are renamed (sangle / sc / ss /
    // sco / sr) because `let` cannot redeclare the prefix's
    // angle / co in the same scope, and the pair's `sy` is renamed
    // to `psy` because it collides with the prefix's `sy`
    // (round-181 direction rule (c)); the pair has no `scale`.
    let sangle = q * 6.2831853;
    let psy = 1.0 + 2.0 * q;
    let stretched = vec2<f32>(tumbled.x, 0.5 + (tumbled.y - 0.5) / psy);
    let sc = (stretched - vec2<f32>(0.5)) * frame.size;
    let ss = sin(sangle);
    let sco = cos(sangle);
    let sr = vec2<f32>(sc.x * sco - sc.y * ss, sc.x * ss + sc.y * sco);
    let coord = sr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
