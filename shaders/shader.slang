struct VSInput {
  float2 pos;
  float3 color;
  float2 uv;
};

struct VertexOutput {
  float4 pos : SV_Position;
  float3 color;
  float2 uv;
};

struct PushConstants {
  float4x4 model;
  float4x4 vp;
};

[[vk::push_constant]] PushConstants matrices;

[shader("vertex")]
VertexOutput vertMain(VSInput in) {
  VertexOutput out;
  out.pos = mul(matrices.vp, mul(matrices.model ,float4(in.pos, 0.0, 1.0)));
  out.color = in.color;
  out.uv = in.uv;
  return out;
}

Sampler2D texture;

[shader("fragment")]
float4 fragMain(VertexOutput in) :SV_Target {
  return texture.Sample(in.uv);
}
