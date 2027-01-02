#include <metal_stdlib>
using namespace metal;

struct VertexIn {
  float3 pos [[attribute(0)]];
  float3 norm[[attribute(1)]];
  float2 uv[[attribute(2)]];
};

struct VertexOut {
  float4 pos [[position]];
  float3 norm;
  float2 uv;
};

struct Matrices {
  float4x4 model;
  float4x4 vp;
};

vertex VertexOut vertexShader(VertexIn in [[stage_in]], constant Matrices &matrices [[buffer(11)]]) {
    VertexOut out;
    out.pos = matrices.vp * matrices.model * float4(in.pos, 1.0);
    out.norm = in.norm;
    out.uv = in.uv;
    return out;
  }

  fragment float4 fragmentShader(VertexOut in [[stage_in]], texture2d<float> diffuse [[texture(0)]]) {
    constexpr sampler textureSampler (mag_filter::linear, min_filter::linear);
    return diffuse.sample(textureSampler, in.uv);
  }
