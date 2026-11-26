struct Params { duration: f32 }

// The clip tumbles, twists and zooms out, turning end over end as it wrings from the centre and shrinks over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, q * 0.5);
    // The pair's twist distance is read from the TUMBLED coord, so the
    // wringing is centred on the turning picture (round-133 finding).
    // Only `angle` and `co` collide with the Tumble prefix (angle/co/
    // sy), so only those two are renamed - `tangle` / `tco` - while
    // the pair's `d`, `scale`, `c`, `s`, `r` stay as shipped (rename
    // only what collides). The pair has no shift term, so Tumble's
    // drop cannot be cancelled (the round-108 Rise-Zoom trap does not
    // apply here).
    let d = distance(tumbled, vec2<f32>(0.5));
    let tangle = q * 6.2831853 * (1.0 - d);
    let scale = 1.0 - 0.5 * q;
    let c = (tumbled - vec2<f32>(0.5)) * frame.size;
    let s = sin(tangle);
    let tco = cos(tangle);
    let r = vec2<f32>(c.x * tco - c.y * s, c.x * s + c.y * tco) / scale;
    let coord = r / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
