/// Shaderele Metal, compilate la pornire. Formulele sunt aceleași ca în `Shading.swift`, folosit de rasterizorul software.
/// `scripts/check-shaders.sh` le verifică sintaxa și tipurile pe Linux.
enum Shaders {
    static let source = #"""
#include <metal_stdlib>
using namespace metal;

constant bool DISSOLVE [[function_constant(0)]]; // doar instanțele care se dizolvă plătesc pentru discard

struct Vert { packed_float3 p; uchar4 a; uchar4 c; uchar4 l; uchar4 uv; };
struct Inst { float4 r0, r1, r2, tint, fx; };
struct FXVert { float4 p, c, uv; };
struct Light { float4 p, c; };
struct Uni { float4x4 vp, shadow; float4 eye, sun, sunColor, sky, ground, fog, focus, params, mist, shade, glow, abyss; };

constant float3 NORMALS[6] = { float3(1,0,0), float3(-1,0,0), float3(0,1,0), float3(0,-1,0), float3(0,0,1), float3(0,0,-1) };
constant float3 TANGENT[6] = { float3(0,0,-1), float3(0,0,1), float3(1,0,0), float3(1,0,0), float3(1,0,0), float3(-1,0,0) };
constant float3 BITANGENT[6] = { float3(0,1,0), float3(0,1,0), float3(0,0,-1), float3(0,0,1), float3(0,1,0), float3(0,1,0) };
constant uint LIQUID = 11, LAVA = 12, METAL = 13, CRYSTAL = 7, BRONZE = 29;

// ---- zgomot
static float h21(float x, float y) {
    float a = fract(x * 0.1031), b = fract(y * 0.1137), c = fract((x + y) * 0.0973 + 0.31);
    float d = a * (b + 19.19) + b * (c + 23.71) + c * (a + 17.13); a += d; b += d;
    return fract((a + b) * (c + d));
}
static float vn(float x, float y) {
    float i = floor(x), j = floor(y), u = x - i, v = y - j, us = u * u * (3.0 - 2.0 * u), vs = v * v * (3.0 - 2.0 * v);
    return mix(mix(h21(i, j), h21(i + 1.0, j), us), mix(h21(i, j + 1.0), h21(i + 1.0, j + 1.0), us), vs);
}
static float ss(float a, float b, float x) { float t = saturate((x - a) / (b - a)); return t * t * (3.0 - 2.0 * t); }

// ---- vârfuri
struct VOut {
    float4 pos [[position]];
    float3 world; float3 local; float3 albedo; float3 baked; float2 uv;
    float ao; float emissive; float blend; float shore;
    float3 normal [[flat]]; float3 tx [[flat]]; float3 ty [[flat]];
    float4 tint [[flat]]; float4 fx [[flat]];
    uint layer [[flat]]; uint second [[flat]]; uint face [[flat]];
};
static float3 place(constant Inst &i, float3 p) { float4 q = float4(p, 1.0); return float3(dot(i.r0, q), dot(i.r1, q), dot(i.r2, q)); }
static float3 turn(constant Inst &i, float3 p) { return float3(dot(i.r0.xyz, p), dot(i.r1.xyz, p), dot(i.r2.xyz, p)); }
static float3 swayed(constant Vert &v, constant Inst &i, float time) { float3 p = place(i, float3(v.p)); p.x += sin(time * 1.7 + p.x + p.z) * float(v.l.w) / 255.0 * 0.09; return p; }

vertex VOut v_main(uint vid [[vertex_id]], uint iid [[instance_id]], constant Vert *verts [[buffer(0)]], constant Inst *insts [[buffer(1)]], constant Uni &u [[buffer(2)]]) {
    constant Vert &v = verts[vid]; constant Inst &i = insts[iid];
    VOut o; uint f = min(uint(v.a.x), 5u);
    o.local = float3(v.p); o.world = swayed(v, i, u.eye.w); o.pos = u.vp * float4(o.world, 1.0);
    o.normal = normalize(turn(i, NORMALS[f])); o.tx = normalize(turn(i, TANGENT[f])); o.ty = normalize(turn(i, BITANGENT[f]));
    float3 c = float3(v.c.xyz) / 255.0;
    o.albedo = c * c; o.baked = float3(v.l.xyz) / 127.5; o.uv = float2(v.uv.xy) / 255.0;
    o.ao = float(v.a.w) / 255.0; o.emissive = float(v.a.z) / 255.0; o.blend = float(v.c.w) / 255.0; o.shore = float(v.uv.w) / 255.0;
    o.tint = i.tint; o.fx = i.fx; o.layer = uint(v.a.y); o.second = uint(v.uv.z); o.face = f;
    return o;
}
vertex float4 v_shadow(uint vid [[vertex_id]], uint iid [[instance_id]], constant Vert *verts [[buffer(0)]], constant Inst *insts [[buffer(1)]], constant Uni &u [[buffer(2)]]) {
    return u.shadow * float4(swayed(verts[vid], insts[iid], u.eye.w), 1.0);
}
// Conturul: fețele din spate, împinse în afară de-a lungul normalei.
struct LineOut { float4 pos [[position]]; float3 c [[flat]]; };
vertex LineOut v_line(uint vid [[vertex_id]], uint iid [[instance_id]], constant Vert *verts [[buffer(0)]], constant Inst *insts [[buffer(1)]], constant Uni &u [[buffer(2)]]) {
    constant Vert &v = verts[vid]; constant Inst &i = insts[iid];
    float3 n = normalize(turn(i, NORMALS[min(uint(v.a.x), 5u)])), p = place(i, float3(v.p)) + n * (0.022 * max(0.5, i.fx.x));
    LineOut o; o.pos = u.vp * float4(p, 1.0); o.c = i.tint.xyz; return o;
}
fragment float4 f_line(LineOut in [[stage_in]]) { return float4(in.c, 0.0); }

// ---- lumină
static float shadowed(depth2d<float> map, float3 p, constant Uni &u) {
    if (u.params.x < 0.5) return 1.0;
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear, compare_func::less_equal);
    float4 q = u.shadow * float4(p, 1.0);
    float2 uv = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5);
    if (uv.x < 0.004 || uv.y < 0.004 || uv.x > 0.996 || uv.y > 0.996) return 1.0;
    float px = 1.7 / max(u.sky.w, 512.0), z = q.z - 0.0010, r = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) r += map.sample_compare(s, uv + float2(float(x), float(y)) * px, z);
    return r / 9.0;
}
struct Lit { float3 diffuse; float3 spec; };
static Lit light(float3 p, float3 n, float3 v, float gloss, float ao, float3 baked, constant Uni &u, constant Light *lights, float sh) {
    float3 sun = u.sun.xyz; float nl = max(0.0, dot(n, sun));
    float3 l = mix(u.ground.xyz, u.sky.xyz, n.y * 0.5 + 0.5) * (0.85 * ao), s = float3(0.0);
    l += u.sunColor.xyz * (u.sun.w * nl * sh * (0.45 + 0.55 * ao)); l += baked * (0.45 + 0.55 * ao);
    float power = 6.0 + 58.0 * gloss * gloss, k = gloss * gloss * 1.3;
    if (k > 0.05) {
        s += u.sunColor.xyz * (pow(max(0.0, dot(n, normalize(sun + v))), power) * k * sh * u.sun.w);
        s += baked * (pow(max(0.0, dot(n, normalize(float3(0.2, 0.7, 0.2) + v))), power * 0.5) * k * 0.6);
    }
    int count = int(u.sunColor.w);
    for (int i = 0; i < count; i++) {
        float3 d = lights[i].p.xyz - p; float len = length(d), r = lights[i].p.w;
        if (len >= r) continue;
        float f = 1.0 - len / r; float3 dir = d / max(len, 0.01), c = lights[i].c.xyz * (f * f);
        l += c * ((0.25 + 0.75 * max(0.0, dot(n, dir))) * (0.5 + 0.5 * ao));
        if (k > 0.05) s += c * (pow(max(0.0, dot(n, normalize(dir + v))), power) * k);
    }
    Lit o; o.diffuse = l; o.spec = s; return o;
}
static float3 fog(float3 c, float3 p, constant Uni &u) {
    float t = u.eye.w, fd = length(p.xz - u.focus.xz);
    float mist = u.mist.w * (1.0 - ss(-0.3, 1.1, p.y)) * ss(2.5, 9.0, fd);
    if (mist > 0.01) mist *= 0.25 + 0.75 * vn(p.x * 0.33 + t * 0.10, p.z * 0.33 - t * 0.07);
    c = mix(c, u.mist.xyz, min(0.75, mist));
    float deep = ss(-0.3, -8.0, p.y);
    c = mix(c, mix(u.mist.xyz * 0.8, u.abyss.xyz, ss(0.1, 1.0, deep)), min(1.0, ss(0.0, 0.8, deep) * 1.05));
    return mix(c, u.fog.xyz, ss(9.5, 21.0, fd) * u.fog.w);
}
static float3 water(VOut in, float3 v, constant Uni &u, constant Light *lights, float t) {
    bool up = in.face == 2u; float3 al = in.albedo * in.tint.xyz;
    float x = floor((up ? in.world.x : in.world.x + in.world.z) * 32.0) / 32.0, y = floor((up ? in.world.z : in.world.y + t * 2.6) * 32.0) / 32.0, s = in.shore;
    if (!up) { // cascadă
        float k = vn(x * 7.0, y * 0.9) * 0.6 + vn(x * 15.0 + 3.0, y * 1.7) * 0.4, foam = ss(0.55, 0.75, k + 0.35 * s);
        return mix(al * (0.35 + 0.6 * k), mix(al * 1.7, float3(0.62, 0.78, 0.82), 0.5), foam * 0.75) * (0.45 + in.baked * 0.45);
    }
    float a = vn(x * 1.3 + t * 0.22, y * 1.3 + t * 0.1), b = vn(x * 2.9 - t * 0.2, y * 2.9 + t * 0.26);
    float3 c = mix(al * 0.16, al * 0.9, ss(0.0, 1.1, s * 0.85 + (a - 0.5) * 0.5)), n = normalize(float3((a - 0.5) * 0.7, 1.0, (b - 0.5) * 0.7));
    Lit l = light(in.world, n, v, 0.95, 1.0, in.baked, u, lights, 0.7);
    c = c * (l.diffuse + 0.35) + l.spec * 0.8 + u.sky.xyz * (0.22 * pow(1.0 - max(0.0, dot(n, v)), 2.0));
    float line = 1.0 - abs(a - b) * 9.0; if (line > 0.35) c += al * (0.35 * line);
    if (s + (b - 0.5) * 0.45 + 0.05 * sin(t * 1.4 + x) > 0.86) c = mix(c, mix(al * 1.6, float3(0.6, 0.72, 0.75), 0.55) * (0.3 + 0.5 * min(1.2, dot(l.diffuse, float3(0.33)))), 0.7);
    return c;
}
static float3 lava(VOut in, float3 v, constant Uni &u, constant Light *lights, texture2d_array<float> colors, float t) {
    constexpr sampler ts(coord::normalized, address::repeat, mag_filter::nearest, min_filter::linear, mip_filter::linear);
    bool up = in.face == 2u;
    float x = floor((up ? in.world.x : in.world.x + in.world.z) * 32.0) / 32.0, y = floor((up ? in.world.z : in.world.y + t * 0.9) * 32.0) / 32.0;
    float w = vn(x * 0.9 + t * 0.12, y * 0.9 - t * 0.09);
    float4 m = colors.sample(ts, float2((x + t * 0.045 + w * 0.22) * 0.5, (up ? y + t * 0.03 + w * 0.22 : y) * 0.5), in.layer);
    float3 mc = m.xyz * m.xyz * 1.5;
    float g = m.w * (0.55 + 0.75 * w) + ss(0.62, 1.05, in.shore + (w - 0.5) * 0.3) * 0.8 + (up ? 0.0 : 0.35);
    if (up) { // bule care cresc și plesnesc
        float2 q = in.world.xz * 0.9, c = floor(q), f = q - c; float h = h21(c.x, c.y);
        if (h > 0.45) { float ph = fract(t * (0.25 + 0.2 * h) + h * 7.0), r = length(f - float2(0.3 + 0.4 * h, 0.3 + 0.4 * fract(h * 9.0))), rad = 0.24 * ph; g += (r < rad ? 0.35 * ph : 0.0) + max(0.0, 1.0 - abs(r - rad) * 26.0) * (1.0 - ph); }
    }
    g = min(1.25, g);
    Lit l = light(in.world, in.normal, v, 0.3, 1.0, in.baked, u, lights, 0.6);
    float3 hot = mix(float3(0.75, 0.07, 0.01), mix(float3(1.25, 0.34, 0.03), float3(1.7, 1.05, 0.28), ss(0.6, 1.2, g)), ss(0.1, 0.7, g));
    return mix(mc * 1.25 * (l.diffuse * 0.7 + float3(0.25, 0.07, 0.03)), hot, ss(0.04, 0.4, g));
}

fragment float4 f_main(VOut in [[stage_in]], constant Uni &u [[buffer(0)]], constant Light *lights [[buffer(1)]], texture2d_array<float> colors [[texture(0)]], depth2d<float> shadowMap [[texture(1)]], texture2d_array<float> surfaces [[texture(2)]]) {
    constexpr sampler ts(coord::normalized, address::clamp_to_edge, mag_filter::nearest, min_filter::linear, mip_filter::linear, max_anisotropy(4));
    float t = u.eye.w, cell = 0.0; uint kind = in.layer / 3u;
    float3 v = normalize(u.eye.xyz - in.world);
    if (DISSOLVE) { if (in.fx.y > 0.0) { cell = h21(floor(in.local.x * 16.0) + floor(in.local.z * 16.0) * 7.0, floor(in.local.y * 16.0)); if (cell < in.fx.y) discard_fragment(); } }
    if (kind == LIQUID) return float4(fog(water(in, v, u, lights, t), in.world, u), 0.0);
    if (kind == LAVA) return float4(fog(lava(in, v, u, lights, colors, t), in.world, u), 1.0); // alfa = căldură, pentru distorsiune
    float4 m = colors.sample(ts, in.uv, in.layer), s = surfaces.sample(ts, in.uv, in.layer);
    float ao = in.ao, lift = 1.0;
    if (in.blend > 0.02) { // al doilea material intră întâi în rosturi
        float px = floor(in.world.x * 32.0) / 32.0, pz = floor((in.world.z + in.world.y) * 32.0) / 32.0;
        float e = in.blend * 1.25 + (vn(px * 2.6, pz * 2.6) - 0.5) * 0.75 + (vn(px * 9.0, pz * 9.0) - 0.5) * 0.25 - (0.3 + 0.4 * s.w);
        if (e > 0.0) { m = colors.sample(ts, in.uv, in.second); s = surfaces.sample(ts, in.uv, in.second); if (e < 0.05) lift = 1.12; }
        else if (e > -0.1) ao *= 0.72;
    }
    float3 mc = m.xyz * m.xyz * (1.5 * lift);
    float2 b = s.xy * (255.0 / 127.5) - 1.0;
    float3 n = normalize(in.normal + in.tx * (b.x * 0.8) + in.ty * (b.y * 0.8)), a = in.albedo * in.tint.xyz * mc * 1.25;
    float sh = dot(in.normal, u.sun.xyz) > 0.0 ? shadowed(shadowMap, in.world + in.normal * 0.05, u) : 0.0;
    Lit l = light(in.world, n, v, s.z, ao, in.baked, u, lights, sh);
    float pulse = 0.8 + 0.2 * sin(t * 2.2 + in.world.x * 0.7 + in.world.z * 0.9), e = saturate(max(in.emissive, m.w * pulse) + in.tint.w);
    float3 c = mix(a * l.diffuse, a * 1.22 + 0.01, e);
    c += l.spec * (kind == METAL || kind == BRONZE ? mix(float3(1.0), a * 1.6, 0.6) : float3(0.7));
    if (kind == CRYSTAL) { float f = 1.0 - max(0.0, dot(n, v)); c += a * (0.10 + 0.6 * f * f); }
    if (u.shade.w > 0.0 && in.normal.y > -0.5 && in.baked.z > 0.02) { // caustice acolo unde ajunge lumina apei
        float q = in.world.x + in.world.y * 0.6, z = in.world.z + in.world.y * 0.6, w = 1.0 - abs(vn(q * 1.7 + t * 0.35, z * 1.7) - vn(q * 1.7, z * 1.7 - t * 0.3)) * 5.0;
        c += a * float3(0.5, 0.95, 1.0) * (max(0.0, w) * u.shade.w * min(1.0, in.baked.z * 1.4));
    }
    float4 fx = in.fx;
    if (fx.w != 0.0) { // obiect fermecat: vene care urcă de-a lungul armei
        float k = min(1.0, abs(fx.w)), w = vn(in.local.y * 9.0 - t * 2.4, (in.local.x + in.local.z) * 14.0), g = max(0.0, 1.0 - abs(w - 0.5) * 7.0) * k * (0.6 + 0.4 * sin(t * 3.0 + in.local.y * 6.0));
        c += (fx.w > 1.5 ? float3(1.0, 0.16, 0.62) : fx.w > 0.0 ? float3(1.0, 0.45, 0.08) : float3(0.2, 0.6, 1.0)) * (g * 1.5) + c * (0.15 * k);
    }
    if (fx.z != 0.0) { float r = 1.0 - max(0.0, dot(in.normal, v)); c += (fx.z > 0.0 ? float3(1.0, 0.72, 0.42) : float3(0.45, 0.75, 1.0)) * (r * r * abs(fx.z) * 0.32); }
    if (fx.x > 0.0) c = c * (1.0 + 1.1 * fx.x) + float3(0.34, 0.29, 0.24) * fx.x;
    if (DISSOLVE) { if (fx.y > 0.0) { float d = cell - fx.y; if (d < 0.14) c += float3(1.4, 0.6, 0.15) * (1.0 - d / 0.14); } }
    return float4(fog(c, in.world, u), 0.0);
}
fragment float4 f_ghost(VOut in [[stage_in]]) { return float4(in.tint.xyz * 0.8, saturate(in.tint.w)); }

// ---- efecte plate
struct FXOut { float4 pos [[position]]; float4 c; float4 q; uint kind [[flat]]; };
vertex FXOut v_fx(uint vid [[vertex_id]], constant FXVert *v [[buffer(0)]], constant Uni &u [[buffer(2)]]) {
    FXOut o; o.pos = u.vp * float4(v[vid].p.xyz, 1.0); o.c = v[vid].c; o.q = v[vid].uv; o.kind = uint(v[vid].p.w + 0.5); return o;
}
// 0 = pericol, 1 = efectul eroului, 2 = inofensiv sau de mediu
static int styleOf(float4 c) { return c.z > c.x ? 1 : c.y > 0.45 ? 2 : 0; }
static float2 ringFX(float r, float an, float R, float k, int style, float t) {
    float d = (1.0 - r) * R, turns = max(6.0, round(R * 7.0)), a = 0.10, hot = 0.0;
    if (r < k) a = style == 0 ? 0.3 + 0.24 * (fract(r * R * 1.6 - t * 1.1 + an * turns / 12.5664) < 0.4 ? 1.0 : 0.0) : 0.2 + 0.08 * r;
    float seg = fract((an + (style == 1 ? t * 0.35 : 0.0)) / 6.2832 * turns);
    if (style == 0) { float tooth = 1.0 - abs(seg - 0.5) * 2.0; if (d < 0.09 + 0.24 * tooth && d > 0.09) a = max(a, 0.8); if (d < 0.075) a = 1.0; }
    else if (style == 1) { if (d < 0.05) a = 1.0; else if (d > 0.24 && d < 0.275) a = max(a, 0.75); else { float y = (d - 0.145) / 0.05, x = (seg - 0.5) * 6.2832 * r * R / turns / 0.05; if (x * x + y * y < 1.0) a = 0.95; } }
    else if (d < 0.07 && seg < 0.6) a = 0.95;
    if (k > 0.02 && k < 0.995 && abs(r - k) * R < 0.045) { a = 1.0; hot = 0.85; }
    return float2(a, hot);
}
static float4 effect(FXOut in, float t) {
    float a = in.c.w; float3 col = in.c.xyz; const float3 white = float3(1.0, 0.97, 0.9); float4 q = in.q; float r = length(q.xy);
    switch (in.kind) {
    case 1u: if (r > 1.0) return float4(0.0); a *= q.z > 0.0 ? min(1.0, (1.0 - r) * 8.0) : (1.0 - r) * (1.0 - r) * 1.6 + (1.0 - r) * 0.3; break;
    case 2u: { float k = 1.0 - abs(q.y); a *= k * k * (3.0 - 2.0 * k); break; }
    case 3u: a *= (1.0 - abs(q.y)) * (0.35 + 0.9 * vn(q.x * 3.0 - t * 5.0, q.y * 5.0 + q.z)) * q.x; break;
    case 4u: { float R = max(0.3, q.w); float2 p = floor(q.xy * R * 26.0) / 26.0 / R; r = length(p); if (r > 1.0) return float4(0.0); float2 s = ringFX(r, atan2(p.y, p.x), R, q.z, styleOf(in.c), t); a *= s.x; col = mix(col, white, s.y); break; }
    case 5u: {
        float ha = floor(q.w / 32.0) / 100.0, R = max(0.3, fmod(q.w, 32.0)); float2 p = floor(q.xy * R * 26.0) / 26.0 / R; r = length(p); float an = atan2(p.y, p.x);
        if (r > 1.0 || abs(an) > ha) return float4(0.0);
        float2 s = ringFX(r, an, R, q.z, styleOf(in.c), t); if ((ha - abs(an)) * r * R < 0.07) s.x = 1.0;
        a *= s.x; col = mix(col, white, s.y); break; }
    case 6u: {
        float L = floor(q.w / 64.0) / 10.0, W = fmod(q.w, 64.0) / 10.0, x = floor(q.x * L * 26.0) / 26.0, y = floor(q.y * W * 13.0) / 26.0;
        float edge = min(min(x, L - x), W * 0.5 - abs(y)), tooth = abs(fract(x * 2.2) - 0.5) * 2.0, k = 0.12, hot = 0.0;
        if (q.x < q.z) k = 0.3 + 0.24 * (fract((x - abs(y)) * 1.6 - t * 1.2) < 0.45 ? 1.0 : 0.0);
        if (styleOf(in.c) == 0 && W * 0.5 - abs(y) < 0.07 + 0.16 * tooth) k = max(k, 0.85);
        if (edge < 0.06) k = 1.0; if (abs(q.x - q.z) * L < 0.06) { k = 1.0; hot = 0.8; }
        a *= k; col = mix(col, white, hot); break; }
    case 7u: { float fib = vn(q.x * 5.0 + q.z, q.y * 16.0), edge = ss(0.6, 0.97, q.y) * (1.0 - ss(0.985, 1.0, q.y)), body = ss(0.0, 0.95, q.y) * ss(0.25, 0.85, fib + 0.45 * q.x); a *= ss(0.0, 0.5, q.x) * min(1.2, body * 0.75 + edge * 1.3 * (0.6 + 0.4 * fib)); col = mix(col, white, min(1.0, edge * q.x * 0.8)); break; }
    case 8u: a *= ss(0.0, 0.7, 1.0 - abs(q.x)) * (0.55 + 0.45 * vn(q.x * 4.0 + q.z, t * 0.25 + q.z)) * ss(0.0, 0.12, q.y) * (1.0 - ss(0.45, 1.0, q.y)); break;
    case 9u: if (r > 1.0) return float4(0.0); a *= (1.0 - r * r) * ss(0.25, 0.8, vn(q.x * 2.2 + q.z + t * 0.12, q.y * 2.2 - t * 0.08) * 0.65 + vn(q.x * 5.0 - t * 0.1, q.y * 5.0 + q.z) * 0.35); break;
    case 10u: {
        float cs = cos(q.w), sn = sin(q.w), x = floor((q.x * cs - q.y * sn) * 24.0) / 24.0, y = floor((q.x * sn + q.y * cs) * 24.0) / 24.0; r = length(float2(x, y)); if (r > 1.0) return float4(0.0);
        float m = abs(x) + abs(y), sq = max(abs(x), abs(y)), k = 0.0;
        if (abs(r - 0.93) < 0.04 || abs(r - 0.78) < 0.02) k = 1.0;
        if (q.z < 0.5) { if (abs(m - 0.7) < 0.05) k = 1.0; }
        else { if (abs(m - 0.74) < 0.045 || abs(sq - 0.53) < 0.035) k = 1.0; if (q.z > 1.5 && (abs(r - 0.3) < 0.035 || (min(abs(x), abs(y)) < 0.03 && r > 0.3 && r < 0.74))) k = 1.0; }
        a *= max(k, (1.0 - r) * 0.3); break; }
    case 11u: { float s = vn(q.x * 3.0 + q.z, q.y * 2.4 - t * 3.4) * 0.6 + vn(q.x * 7.0 + q.z, q.y * 5.0 - t * 6.0) * 0.4, w = (1.0 - q.y) * (0.55 + 0.45 * ss(0.0, 0.15, q.y)), k = ss(0.05, 0.4, s + 0.35 - abs(q.x) / max(0.05, w) * 0.55 - q.y * 0.55) * ss(0.0, 0.16, q.y + 0.10 * (1.0 - abs(q.x))); a *= k; col = mix(col, float3(1.4, 1.05, 0.45), ss(0.55, 1.0, k * (1.0 - q.y) * (1.25 - abs(q.x)))); break; }
    case 12u: { if (r > 1.0) return float4(0.0); float hx = abs(fract(q.x * 3.2 + t * 0.1) - 0.5), hy = abs(fract(q.y * 3.2 + (fract(q.x * 1.6) > 0.5 ? 0.5 : 0.0)) - 0.5), line = max(hx, hy) > 0.44 ? 0.55 : 0.0; a *= min(1.0, r * r * r * 0.9 + line * (0.4 + 0.6 * r)); break; }
    default: break;
    }
    return float4(col, saturate(a));
}
fragment float4 f_blend(FXOut in [[stage_in]], constant Uni &u [[buffer(0)]]) { return effect(in, u.eye.w); }
fragment float4 f_add(FXOut in [[stage_in]], constant Uni &u [[buffer(0)]]) { float4 c = effect(in, u.eye.w); return float4(c.xyz * (c.w * 1.5), 0.0); }

// ---- imagine finală
struct Quad { float4 pos [[position]]; float2 uv; };
vertex Quad v_quad(uint vid [[vertex_id]]) { float2 p = float2(float((vid << 1) & 2u), float(vid & 2u)); Quad o; o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0); o.uv = float2(p.x, 1.0 - p.y); return o; }

fragment float4 f_bright(Quad in [[stage_in]], texture2d<float> t [[texture(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 px = 1.0 / float2(float(t.get_width()), float(t.get_height()));
    float3 c = float3(0.0);
    for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) { float3 q = min(t.sample(s, in.uv + (float2(float(x), float(y)) * 2.0 - 1.0) * px).xyz, float3(3.0)); float l = max(q.x, max(q.y, q.z)); c += q * (max(0.0, l - 1.0) / max(l, 0.01)); }
    return float4(c * 0.25, 1.0);
}
fragment float4 f_blur(Quad in [[stage_in]], texture2d<float> t [[texture(0)]], constant float2 &dir [[buffer(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 px = dir / float2(float(t.get_width()), float(t.get_height()));
    float3 c = t.sample(s, in.uv).xyz * 0.227;
    c += (t.sample(s, in.uv + px * 1.385).xyz + t.sample(s, in.uv - px * 1.385).xyz) * 0.316;
    c += (t.sample(s, in.uv + px * 3.231).xyz + t.sample(s, in.uv - px * 3.231).xyz) * 0.07;
    return float4(c, 1.0);
}
fragment float4 f_final(Quad in [[stage_in]], texture2d<float> t [[texture(0)]], texture2d<float> bloom [[texture(1)]], constant Uni &u [[buffer(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 uv = in.uv;
    if (u.glow.w > 0.0) { // aerul tremură deasupra lavei
        float h = max(t.sample(s, uv).w, t.sample(s, uv + float2(0.0, 0.035)).w * 0.7) * u.glow.w;
        if (h > 0.01) uv += float2(sin(uv.y * 120.0 + u.eye.w * 7.0), cos(uv.x * 90.0 + u.eye.w * 5.0) * 0.6) * (0.0014 * h);
    }
    float3 c = t.sample(s, uv).xyz;
    if (u.params.z > 0.5) c += bloom.sample(s, uv).xyz * 0.55;
    c *= u.params.y;
    c = saturate((c * (c * 2.51 + 0.03)) / (c * (c * 2.43 + 0.59) + 0.14));
    float l = dot(c, float3(0.3, 0.59, 0.11));
    c = max(mix(float3(l), c, u.params.w), float3(0.0));
    c *= mix(u.shade.xyz, u.glow.xyz, ss(0.03, 0.5, l));          // umbrele trag spre culoarea zonei, luminile spre soare
    float2 q = in.uv - 0.5; float d = dot(q, q);
    c *= 1.0 - d * 0.42;                                          // vinietă
    c = mix(c, float3(0.75, 0.04, 0.02), u.focus.w * saturate(d * 2.2) * 0.75); // puls roșu la rănire
    return float4(sqrt(saturate(c)), 1.0);
}
"""#
}
