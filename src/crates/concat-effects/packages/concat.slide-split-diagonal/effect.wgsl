struct Params { distance: f32 }

// The new shot splits in from two corners, meeting along the diagonal.
fn transition(uv: vec2<f32>, progress: f32) -> vec4<f32> {
    let p = smoothstep(0.0, 1.0, progress);
    let dist = params.distance / 100.0;
    var coord = uv;
    if (uv.x + uv.y < 1.0) {
        coord = uv + vec2<f32>(dist * (1.0 - p), dist * (1.0 - p));
    } else {
        coord = uv - vec2<f32>(dist * (1.0 - p), dist * (1.0 - p));
    }
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return from_at(uv);
    }
    return to_at(coord);
}
