struct Params { distance: f32 }

// The new shot slides in amur falcons by amur falcons, cell by cell.
fn transition(uv: vec2<f32>, progress: f32) -> vec4<f32> {
    let p = smoothstep(0.0, 1.0, progress);
    let dist = params.distance / 100.0;
    let cell = floor(uv * vec2<f32>(768.0, 768.0));
    let dir = (cell.x * 2.0 + cell.y * 2.0) % 2.0;
    let coord = uv + vec2<f32>(dist * (1.0 - p) * (1.0 - dir * 2.0), 0.0);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return from_at(uv);
    }
    return to_at(coord);
}
