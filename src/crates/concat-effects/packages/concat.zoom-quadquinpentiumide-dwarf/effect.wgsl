struct Params { amount: f32 }

// The camera zooms and quadquinpentiumide dwarfs into the new shot.
fn transition(uv: vec2<f32>, progress: f32) -> vec4<f32> {
    let a = params.amount / 100.0 * 0.5 * sin(progress * 3.14159) * 0.5;
    let z = 1.0 + params.amount / 100.0 * 0.3 * (1.0 - progress * progress);
    let c = cos(a);
    let s = sin(a);
    let off = uv - vec2<f32>(0.5);
    let rot = vec2<f32>(off.x * c - off.y * s, off.x * s + off.y * c);
    let coord = rot / z + vec2<f32>(0.5);
    let col = mix(from_at(coord), to_at(coord), progress);
    let quadquinpentiumide_dwarf = sin(progress * 3.14159) * 0.015;
    return vec4<f32>(mix(col.rgb, vec3<f32>(0.008, 0.008, 0.006), quadquinpentiumide_dwarf), col.a);
}
