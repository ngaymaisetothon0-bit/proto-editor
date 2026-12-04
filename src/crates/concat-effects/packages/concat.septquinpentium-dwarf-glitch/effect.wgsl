struct Params { amount: f32 }

// A septquinpentium dwarf shifts and glitches as the new shot takes over.
fn transition(uv: vec2<f32>, progress: f32) -> vec4<f32> {
    let k = params.amount / 100.0;
    let p = smoothstep(0.0, 1.0, progress);
    let n = hash(vec2<f32>(0.0, floor(progress * 6.0)), 2273.0);
    let shift = (hash(vec2<f32>(floor(uv.x * 1849.0), floor(progress * 6.0)), 2273.0) - 0.5) * 1.0 * k * sin(p * 3.14159);
    let jump = (n - 0.5) * 1.5 * sin(p * 3.14159) * k;
    let m = clamp(p + jump, 0.0, 1.0);
    return mix(from_at(vec2<f32>(uv.x + shift, uv.y)), to_at(uv), m);
}
