struct Params { distance: f32 }

// The new shot slides in arm by arm, spiral by spiral.
fn transition(uv: vec2<f32>, progress: f32) -> vec4<f32> {
    let p = smoothstep(0.0, 1.0, progress);
    let dist = params.distance / 100.0;
    let a = atan2(uv.y - 0.5, uv.x - 0.5);
    let d = length(uv - vec2<f32>(0.5)) * 4.0;
    let cell = floor(d + a / 3.14159);
    let dir = (cell) % 2.0;
    let coord = uv + vec2<f32>(dist * (1.0 - p) * (1.0 - dir * 2.0), 0.0);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return from_at(uv);
    }
    return to_at(coord);
}
