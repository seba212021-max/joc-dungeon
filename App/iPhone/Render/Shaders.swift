/// Shaderele Metal, compilate la pornire. Formulele de lumină sunt aceleași ca în SoftwareRenderer.
enum Shaders {
    static let source = #"""
#include <metal_stdlib>
using namespace metal;

struct Vert { packed_float3 p; uchar4 a; uchar4 c; uchar4 l; uchar4 uv; };
struct Inst { float4 r0, r1, r2, tint, fx; };
struct FXVert { float4 p, c, uv; };
struct Light { float4 p, c; };
struct Uni { float4x4 vp, shadow; float4 eye, sun, sunColor, sky, ground, fog, focus, params; };

constant float3 NORMALS[6] = { float3(1,0,0), float3(-1,0,0), float3(0,1,0), float3(0,-1,0), float3(0,0,1), float3(0,0,-1) };

struct VOut {
    float4 pos [[position]];
    float3 world; float3 normal; float3 albedo; float3 baked; float2 uv;
    float ao; float emissive;
    float3 tint; float4 fx;
    uint layer [[flat]];
};

static float3 place(constant Inst &i, float3 p) { float4 q = float4(p, 1); return float3(dot(i.r0, q), dot(i.r1, q), dot(i.r2, q)); }
static float3 turn(constant Inst &i, float3 p) { return float3(dot(i.r0.xyz, p), dot(i.r1.xyz, p), dot(i.r2.xyz, p)); }

vertex VOut v_main(uint vid [[vertex_id]], uint iid [[instance_id]], constant Vert *verts [[buffer(0)]], constant Inst *insts [[buffer(1)]], constant Uni &u [[buffer(2)]]) {
    constant Vert &v = verts[vid]; constant Inst &i = insts[iid];
    VOut o;
    o.world = place(i, float3(v.p));
    o.pos = u.vp * float4(o.world, 1);
    o.normal = normalize(turn(i, NORMALS[min(uint(v.a.x), 5u)]));
    float3 c = float3(v.c.xyz) / 255.0;
    o.albedo = c * c;
    o.baked = float3(v.l.xyz) / 127.5;
    o.uv = float2(v.uv.xy) / 255.0;
    o.ao = float(v.a.w) / 255.0;
    o.emissive = float(v.a.z) / 255.0 + i.tint.w;
    o.tint = i.tint.xyz; o.fx = i.fx; o.layer = v.a.y;
    return o;
}

vertex float4 v_shadow(uint vid [[vertex_id]], uint iid [[instance_id]], constant Vert *verts [[buffer(0)]], constant Inst *insts [[buffer(1)]], constant Uni &u [[buffer(2)]]) {
    return u.shadow * float4(place(insts[iid], float3(verts[vid].p)), 1);
}

static float shadowed(depth2d<float> map, float3 p, constant Uni &u) {
    if (u.params.x < 0.5) return 1.0;
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear, compare_func::less_equal);
    float4 q = u.shadow * float4(p, 1);
    float2 uv = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5);
    if (any(uv < 0.004) || any(uv > 0.996)) return 1.0;
    float px = 1.0 / max(u.sky.w, 512.0), z = q.z - 0.0009, r = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) r += map.sample_compare(s, uv + float2(x, y) * px * 1.1, z);
    return r / 9.0;
}
static float smoothRange(float a, float b, float x) { float t = saturate((x - a) / (b - a)); return t * t * (3 - 2 * t); }

fragment float4 f_main(VOut in [[stage_in]], constant Uni &u [[buffer(0)]], constant Light *lights [[buffer(1)]], texture2d_array<float> tex [[texture(0)]], depth2d<float> shadowMap [[texture(1)]]) {
    constexpr sampler ts(coord::normalized, address::repeat, mag_filter::nearest, min_filter::linear, mip_filter::linear, max_anisotropy(4));
    float2 uv = in.uv;
    float wobble = 1.0;
    if (in.layer == 11u || in.layer == 12u) { // lichid și lavă: textura curge în spațiul lumii
        float t = u.eye.w * (in.layer == 12u ? 0.05 : 0.12);
        uv = floor((in.world.xz * 0.5) * 32.0) / 32.0 + float2(t, t * 0.6);
        float w = tex.sample(ts, uv * 1.7 - float2(t * 1.6, 0.0), in.layer).r;
        wobble = 0.72 + 0.6 * w;
    }
    float3 a = in.albedo * in.tint * (tex.sample(ts, uv, in.layer).r * 1.25) * wobble;
    float3 n = normalize(in.normal), sun = u.sun.xyz;
    float nl = max(0.0, dot(n, sun));
    float sh = nl > 0.0 ? shadowed(shadowMap, in.world + n * 0.04, u) : 1.0;
    float3 l = mix(u.ground.xyz, u.sky.xyz, n.y * 0.5 + 0.5) * (0.85 * in.ao);
    l += u.sunColor.xyz * (u.sun.w * nl * sh * (0.4 + 0.6 * in.ao));
    l += in.baked * (0.5 + 0.5 * in.ao);
    int count = int(u.sunColor.w);
    for (int k = 0; k < count; k++) {
        float3 d = lights[k].p.xyz - in.world; float len = length(d), r = lights[k].p.w;
        if (len < r) { float f = 1.0 - len / r; l += lights[k].c.xyz * (f * f * (0.3 + 0.7 * max(0.0, dot(n, d / max(len, 0.01))))); }
    }
    float e = saturate(in.emissive);
    float3 c = mix(a * l, a * 1.55 + 0.02, e);
    float3 v = normalize(u.eye.xyz - in.world);
    float rim = pow(1.0 - max(0.0, dot(n, v)), 3.0) * in.fx.z;
    c += (in.tint * 0.5 + 0.2) * rim * 0.45;
    c = mix(c, float3(1.3, 1.25, 1.15), saturate(in.fx.x));
    float fd = length(in.world.xz - u.focus.xz);
    float f = min(1.0, smoothRange(9.0, 19.0, fd) * u.fog.w + smoothRange(0.0, -2.6, in.world.y));
    return float4(mix(c, u.fog.xyz, f), 1.0);
}

fragment float4 f_ghost(VOut in [[stage_in]]) { return float4(in.tint * 0.8, saturate(in.emissive)); }

struct FXOut { float4 pos [[position]]; float4 c; float3 uv; uint kind [[flat]]; };
vertex FXOut v_fx(uint vid [[vertex_id]], constant FXVert *v [[buffer(0)]], constant Uni &u [[buffer(2)]]) {
    FXOut o; o.pos = u.vp * float4(v[vid].p.xyz, 1); o.c = v[vid].c; o.uv = v[vid].uv.xyz; o.kind = uint(v[vid].p.w + 0.5); return o;
}
static float fxAlpha(FXOut in) {
    float a = in.c.w;
    if (in.kind == 1u) { float r = length(in.uv.xy); if (r > 1.0) return 0.0; a *= in.uv.z > 0.0 ? min(1.0, (1.0 - r) * 8.0) : (1.0 - r) * (1.0 - r) * 1.6 + (1.0 - r) * 0.3; }
    else if (in.kind == 2u) { float k = 1.0 - abs(in.uv.y); a *= k * k * (3.0 - 2.0 * k); }
    else if (in.kind == 3u) { float b = max(in.uv.x, abs(in.uv.y)); a *= b > 0.94 ? 1.0 : in.uv.x < in.uv.z ? 0.5 : 0.2; }
    return saturate(a);
}
fragment float4 f_blend(FXOut in [[stage_in]]) { return float4(in.c.xyz, fxAlpha(in)); }
fragment float4 f_add(FXOut in [[stage_in]]) { return float4(in.c.xyz * (fxAlpha(in) * 1.5), 0.0); }

struct Quad { float4 pos [[position]]; float2 uv; };
vertex Quad v_quad(uint vid [[vertex_id]]) { float2 p = float2(float((vid << 1) & 2u), float(vid & 2u)); Quad o; o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0); o.uv = float2(p.x, 1.0 - p.y); return o; }

fragment float4 f_bright(Quad in [[stage_in]], texture2d<float> t [[texture(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 px = 1.0 / float2(t.get_width(), t.get_height());
    float3 c = float3(0.0);
    for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) { float3 q = min(t.sample(s, in.uv + (float2(x, y) * 2.0 - 1.0) * px).xyz, 8.0); float l = max(q.x, max(q.y, q.z)); c += q * (max(0.0, l - 0.85) / max(l, 0.01)); }
    return float4(c * 0.25, 1.0);
}
fragment float4 f_blur(Quad in [[stage_in]], texture2d<float> t [[texture(0)]], constant float2 &dir [[buffer(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 px = dir / float2(t.get_width(), t.get_height());
    float3 c = t.sample(s, in.uv).xyz * 0.227;
    c += (t.sample(s, in.uv + px * 1.385).xyz + t.sample(s, in.uv - px * 1.385).xyz) * 0.316;
    c += (t.sample(s, in.uv + px * 3.231).xyz + t.sample(s, in.uv - px * 3.231).xyz) * 0.07;
    return float4(c, 1.0);
}
fragment float4 f_final(Quad in [[stage_in]], texture2d<float> t [[texture(0)]], texture2d<float> bloom [[texture(1)]], constant Uni &u [[buffer(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float3 c = t.sample(s, in.uv).xyz;
    if (u.params.z > 0.5) c += bloom.sample(s, in.uv).xyz * 0.8;
    c *= u.params.y;
    c = saturate((c * (c * 2.51 + 0.03)) / (c * (c * 2.43 + 0.59) + 0.14));
    float l = dot(c, float3(0.3, 0.59, 0.11));
    c = max(mix(float3(l), c, u.params.w), 0.0);
    float2 q = in.uv - 0.5; float d = dot(q, q);
    c *= 1.0 - d * 0.55;                                          // vinietă
    c = mix(c, float3(0.75, 0.04, 0.02), u.focus.w * saturate(d * 2.2) * 0.75); // puls roșu la rănire
    return float4(sqrt(c), 1.0);
}
"""#
}
