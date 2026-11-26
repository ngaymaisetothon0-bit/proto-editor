struct Params { duration: f32 }

// The clip flips, tumbles and slides out, turning like a card as it rolls and glides away over its last half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    // Seconds left of the clip, or a very long time where the clip has no
    // known end - a treatment, a probe - so the look holds its rest there.
    let remain = select(1e9, frame.clip_duration - frame.clip_time, frame.clip_duration > 0.0);
    let q = 1.0 - clamp(remain / max(params.duration, 0.001), 0.0, 1.0);
    let angle = q * 1.5707963;
    let co = cos(angle);
    let sx = 0.5 + (uv.x - 0.5) / max(co, 0.08);
    let flipped = vec2<f32>(sx, uv.y);
    let tangle = q * 6.2831853;
    // The tumble-slide rotation is taken in pixels, so a frame
    // wider than it is tall turns rigidly rather than shearing.
    // Its locals are renamed (tangle / tc / ts / tco / tr) because
    // `let` cannot redeclare Flip's angle / co in the same scope.
    let tc = (flipped - vec2<f32>(0.5)) * frame.size;
    let ts = sin(tangle);
    let tco = cos(tangle);
    let tr = vec2<f32>(tc.x * tco - tc.y * ts, tc.x * ts + tc.y * tco);
    let coord = tr / frame.size + vec2<f32>(0.5) + vec2<f32>(q * 0.5, 0.0);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = 1.0 - smoothstep(0.0, 1.0, q);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
