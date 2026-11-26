struct Params { duration: f32 }

// The clip swings, flips and spins in, rocking as it turns around two axes at once over the first half-second.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let t = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let p = 1.0 - pow(1.0 - t, 3.0);
    // Pendulum: rocks back and forth, amplitude dying away as p -> 1.
    let angle = (1.0 - p) * 0.5 * cos(t * 9.42477796);
    let scale = 0.9 + 0.1 * p;
    // The turn is taken in pixels, so a frame wider than it is tall
    // turns rigidly rather than shearing.
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co) / scale;
    let turned = r / frame.size + vec2<f32>(0.5);
    // The pair's flip squeezes the TURNED y, so it stays attached to
    // the turning picture instead of fixed in frame space; its
    // rotation is a second rigid turn with NO scale division (pr is
    // not divided by any scale, while the prefix's r is divided by
    // scale). Only the rotation locals are renamed (pc/ps/pco/pr);
    // the flip locals angle_x/co_x/sy/angle_z do not collide.
    let angle_x = (1.0 - p) * 1.5707963;
    let co_x = cos(angle_x);
    let sy = 0.5 + (turned.y - 0.5) / max(co_x, 0.08);
    let angle_z = (1.0 - p) * 3.14159265;
    let pc = (vec2<f32>(turned.x, sy) - vec2<f32>(0.5)) * frame.size;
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
