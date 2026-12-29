#!/bin/bash
# Verifică pe Linux sintaxa și tipurile shaderelor Metal, cu un strat subțire peste vectorii lui clang.
# Nu înlocuiește compilatorul Metal, dar prinde greșelile înainte de CI.
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm --network none -v "$PWD:/w:ro" -w /w swift:6.2-noble bash -c '
mkdir -p /tmp/s && cat > /tmp/s/shim.h <<"H"

typedef unsigned int uint; typedef unsigned char uchar;
typedef float float2 __attribute__((ext_vector_type(2))); typedef float float3 __attribute__((ext_vector_type(3))); typedef float float4 __attribute__((ext_vector_type(4)));
typedef uchar uchar2 __attribute__((ext_vector_type(2))); typedef uchar uchar3 __attribute__((ext_vector_type(3))); typedef uchar uchar4 __attribute__((ext_vector_type(4)));
struct packed_float3 { float x, y, z; };
struct float4x4 { float4 c[4]; }; float4 operator*(const float4x4 &, float4);
#define constant const
#define thread
#define vertex
#define fragment
inline float2 mk2(float x) { return x; } inline float2 mk2(float x, float y) { float2 r; r.x = x; r.y = y; return r; } inline float2 mk2(uchar2 v) { return mk2(v.x, v.y); } inline float2 mk2(float2 v) { return v; }
inline float3 mk3(float x) { return x; } inline float3 mk3(float x, float y, float z) { float3 r; r.x = x; r.y = y; r.z = z; return r; } inline float3 mk3(uchar3 v) { return mk3(v.x, v.y, v.z); } inline float3 mk3(packed_float3 v) { return mk3(v.x, v.y, v.z); }
inline float4 mk4(float x) { return x; } inline float4 mk4(float x, float y, float z, float w) { float4 r; r.x = x; r.y = y; r.z = z; r.w = w; return r; } inline float4 mk4(float2 v, float z, float w) { return mk4(v.x, v.y, z, w); } inline float4 mk4(float3 v, float w) { return mk4(v.x, v.y, v.z, w); }
#define F1(n) float n(float); float2 n(float2); float3 n(float3); float4 n(float4);
#define F2(n) float n(float, float); float2 n(float2, float2); float3 n(float3, float3); float4 n(float4, float4);
#define F2S(n) float2 n(float2, float); float3 n(float3, float);
namespace msl { F1(sin) F1(cos) F1(sqrt) F1(floor) F1(fract) F1(abs) F1(saturate) F1(round) F2(pow) F2(fmod) F2(min) F2(max) F2S(min) F2S(max) uint min(uint, uint); int min(int, int); int max(int, int);
float atan2(float, float); float dot(float2, float2); float dot(float3, float3); float dot(float4, float4); float length(float2); float length(float3); float3 normalize(float3); float2 normalize(float2);
float mix(float, float, float); float2 mix(float2, float2, float); float3 mix(float3, float3, float); float4 mix(float4, float4, float); float3 mix(float3, float3, float3); void discard_fragment(); F1(exp) F2S(mod_) float3 cross(float3, float3); float3 reflect(float3, float3); float clamp(float, float, float); float2 clamp(float2, float2, float2); float3 clamp(float3, float3, float3); }
using namespace msl;
namespace coord { enum E { normalized }; } namespace address { enum E { clamp_to_edge, repeat }; } namespace filter { enum E { linear, nearest }; } namespace mag_filter { enum E { nearest }; } namespace min_filter { enum E { linear }; } namespace mip_filter { enum E { linear }; } namespace compare_func { enum E { less_equal }; }
inline constexpr int max_anisotropy(int x) { return x; }
struct sampler { template <class... T> constexpr sampler(T...) {} };
template <class T> struct texture2d { float4 sample(sampler, float2) const; uint get_width() const; uint get_height() const; };
struct level { level(float) {} };
template <class T> struct texture2d_array { float4 sample(sampler, float2, uint) const; float4 sample(sampler, float2, uint, level) const; };
template <class T> struct depth2d { float sample_compare(sampler, float2, float) const; float sample(sampler, float2) const; };
H
awk "/static let source = #/{f=1;next} /^\"\"\"#/{f=0} f" App/iPhone/Render/Shaders.swift | sed -E "s/#include <metal_stdlib>/#include \"shim.h\"/; s/using namespace metal;//; s/constant bool (DISSOLVE|ULTRA|WORLD).*/const bool \1 = true;/; s/\\[\\[[a-z_]+(\\([0-9]+\\))?(, function_constant\\([A-Z]+\\))?\\]\\]//g; s/\\bfloat([234])\\(/mk\\1(/g" > /tmp/s/a.cpp
clang++ -std=c++17 -Xclang -cl-single-precision-constant -fsyntax-only -Wall -Wno-unused-function -Wno-misleading-indentation -Wno-unused-const-variable /tmp/s/a.cpp && echo "shadere: ok"'
