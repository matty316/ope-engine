#include <metal_stdlib>
using namespace metal;

struct VertexIn {
  float3 pos [[attribute(0)]];
  float3 norm[[attribute(1)]];
  float2 uv[[attribute(2)]];
};

struct VertexOut {
  float4 pos;
  float3 norm;
  float2 uv;
};

vertex float4 vertexShader(VertexIn in [[stage_in]]) {
    return float4(in.pos, 1.0);
  }

  fragment float4 fragmentShader(float4 vertexOutPositions[[stage_in]]) {
    return float4(182.0f/255.0f, 240.0f/255.0f, 228.0f/255.0f, 1.0f);
  }
