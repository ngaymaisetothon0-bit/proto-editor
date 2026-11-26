struct Params { words: f32, boundary1: f32, boundary2: f32, boundary3: f32, boundary4: f32, boundary5: f32, boundary6: f32, boundary7: f32, boundary8: f32, boundary9: f32, highlight_r: f32, highlight_g: f32, highlight_b: f32, important: f32 }

// For a title clip: the word being spoken is tinted the highlight colour, and the important word stays tinted when one is named. With no words set, the picture passes through unchanged.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let c = sample(uv);
    let n = params.words;
    if (n < 1.0) {
        return c;
    }
    // Progress through the clip, 0..1.
    let p = clamp(frame.clip_time / max(frame.clip_duration, 0.001), 0.0, 1.0);
    // The word being spoken: the count of boundaries the progress has
    // passed, never past the last word there is. Nine boundaries for ten
    // words at most - a Chinese cue of ten characters gets one each.
    // The loop's bound is a constant, so the shader still unrolls cleanly.
    let bounds = array<f32, 9>(params.boundary1, params.boundary2, params.boundary3, params.boundary4, params.boundary5, params.boundary6, params.boundary7, params.boundary8, params.boundary9);
    var active_word = 0.0;
    for (var i: i32 = 0; i < 9; i = i + 1) {
        if (p >= bounds[i]) {
            active_word = f32(i + 1);
        }
    }
    active_word = min(active_word, n - 1.0);
    // The word painted at this pixel, 0 for the first word.
    let w = round(reveal_order(uv) * (n - 1.0));
    if (w == active_word || w == params.important) {
        let hl = vec3<f32>(params.highlight_r, params.highlight_g, params.highlight_b);
        // Multiply, not replace: the glyphs keep their shape and alpha,
        // and the shadow and plate stay dark instead of turning gold.
        return vec4<f32>(c.rgb * hl, c.a);
    }
    return c;
}
