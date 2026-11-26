struct Params { duration: f32 }

// The clip tumbles, flips and spins in, turning end over end as it turns around two axes at once over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    let angle = (1.0 - p) * 1.5707963;
    let co = cos(angle);
    let sy = 0.5 + (uv.y - 0.5) / max(co, 0.08);
    let tumbled = vec2<f32>(uv.x, sy) - vec2<f32>(0.0, (1.0 - p) * 0.5);
    // The pair's flip squeezes the TUMBLED y, so it stays attached to
    // the turning picture instead of fixed in frame space; its
    // rotation is a rigid turn with NO scale division (pr is not
    // divided by any scale). Only the rotation locals are renamed
    // (pc/ps/pco/pr); the flip locals angle_x/co_x/angle_z do not
    // collide, and the pair's sy is renamed psy here because it
    // collides with the Tumble prefix's sy (direction rule (c)).
    let angle_x = (1.0 - p) * 1.5707963;
    let co_x = cos(angle_x);
    let psy = 0.5 + (tumbled.y - 0.5) / max(co_x, 0.08);
    let angle_z = (1.0 - p) * 3.14159265;
    let pc = (vec2<f32>(tumbled.x, psy) - vec2<f32>(0.5)) * frame.size;
    let ps = sin(angle_z);
    let pco = cos(angle_z);
    let pr = vec2<f32>(pc.x * pco - pc.y * ps, pc.x * ps + pc.y * pco);
    let coord = pr / frame.size + vec2<f32>(0.5);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    let out = sample(coord);
    let fade = smoothstep(0.0, 1.0, t);
    return vec4<f32>(out.rgb * fade, out.a * fade);
}
