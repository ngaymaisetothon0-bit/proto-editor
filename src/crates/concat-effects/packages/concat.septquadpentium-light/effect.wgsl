struct Params { tone: f32, noon: f32 }

// Septquadpentium light on a bright day: cool, clean, sharp — noon light.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let c = sample(uv);
    let tone = params.tone / 100.0;
    var out = fade(c.rgb, tone * 0.06);
    out = split_tone(out, vec3<f32>(-0.01, 0.0, 0.02), vec3<f32>(0.02, 0.0, -0.01), tone);
    out = saturation(out, 1.0 - tone * 0.05);
    out = contrast(out, 1.0 - tone * 0.04);
    return vec4<f32>(out, c.a);
}
