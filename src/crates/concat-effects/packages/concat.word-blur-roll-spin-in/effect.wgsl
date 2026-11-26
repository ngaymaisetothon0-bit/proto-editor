struct Params { duration: f32 }

// Rotate a point around the picture centre by `angle` radians,
// in pixels so a wide frame turns rigidly rather than shearing.
fn roll_coord(uv: vec2<f32>, angle: f32) -> vec2<f32> {
    let c = (uv - vec2<f32>(0.5)) * frame.size;
    let s = sin(angle);
    let co = cos(angle);
    let r2 = vec2<f32>(c.x * co - c.y * s, c.x * s + c.y * co);
    return r2 / frame.size + vec2<f32>(0.5);
}
// Rotate a point around the picture centre by `angle` radians.
fn spin_coord(uv: vec2<f32>, angle: f32) -> vec2<f32> {
    let ca = cos(angle);
    let sa = sin(angle);
    let d = uv - vec2<f32>(0.5);
    return vec2<f32>(d.x * ca - d.y * sa, d.x * sa + d.y * ca) + vec2<f32>(0.5);
}
// Each word rolls into place, turning once as it glides to the centre and spinning a quarter turn more, sharpening out of a soft blur, one after another.
fn effect(uv: vec2<f32>) -> vec4<f32> {
    let p = clamp(frame.clip_time / max(params.duration, 0.001), 0.0, 1.0);
    let w = clamp((p - reveal_order(uv) * 0.75) * 4.0, 0.0, 1.0);
    // The roll from word-blur-roll-in and the spin from
    // word-blur-spin-in, both driven by the same per-word progress.
    // A full turn plus a glide plus a quarter turn, whose second
    // motion differs from round 31's roll-zoom settle scale and
    // round 41's roll-drop fall. Both turns are uniform, so they
    // add to a clean net rotation of (1 - w) * 3pi/2 - unlike round
    // 40's rejected tumble-spin, whose equal-and-opposite turns
    // cancel, and unlike twist-spin, whose differential rotation
    // varies by distance from the centre. The glide is what makes
    // it a roll, not just a faster spin. At w = 1 the roll angle
    // is 0, the glide is 0 and the spin angle is 0, so the word
    // sits at its rest place.
    let roll = (1.0 - w) * 6.2831853;
    let glide = -(1.0 - w) * 0.8;
    let spin = -(1.0 - w) * 1.5707963;
    let coord = spin_coord(roll_coord(uv, roll) + vec2<f32>(glide, 0.0), spin);
    if (coord.x < 0.0 || coord.x > 1.0 || coord.y < 0.0 || coord.y > 1.0) {
        return vec4<f32>(0.0);
    }
    // The same 3x3 box blur text-blur-in uses: at full progress the
    // radius is 0, so all nine taps read the same pixel and the
    // picture is exactly sharp.
    let r = texel() * (1.0 - w) * 8.0;
    var sum = vec4<f32>(0.0);
    for (var y: i32 = -1; y <= 1; y++) {
        for (var x: i32 = -1; x <= 1; x++) {
            sum += sample(coord + vec2<f32>(f32(x), f32(y)) * r);
        }
    }
    let c = sum / 9.0;
    return vec4<f32>(c.rgb * w, c.a * w);
}
