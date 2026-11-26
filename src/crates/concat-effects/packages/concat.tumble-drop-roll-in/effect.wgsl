struct Params { duration: f32 }

// The clip tumbles, drops and rolls in, turning end over end as its turn settles and it falls into place over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    let d = t * t;
    let dang = (1.0 - d) * 0.5;
    let dc = cos(dang);
    let ds = sin(dang);
    let drel = (tumbled - vec2<f32>(0.5)) * frame.size;
    let drot = vec2<f32>(dc * drel.x - ds * drel.y, ds * drel.x + dc * drel.y);
    let coord = drot / frame.size + vec2<f32>(0.5) + vec2<f32>(0.0, -(1.0 - d) * 0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
