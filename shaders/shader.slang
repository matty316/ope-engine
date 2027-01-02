struct VSInput {
  float3 pos;
  float3 norm;
  float2 uv;
};

struct VertexOutput {
  float4 pos : SV_Position;
  float3 norm;
  float2 uv;
};

struct UBO {
  column_major float4x4 vp;
};

struct PushConstants {
  float4x4 model;
  float4 color;
};

[[vk::push_constant]] PushConstants pc;
[[vk::binding(0, 0)]] ConstantBuffer<UBO> ubo;
[[vk::binding(0, 1)]] Sampler2D texture;

[shader("vertex")]
VertexOutput vertMain(VSInput in) {
  VertexOutput out;
  out.pos = mul(ubo.vp, mul(pc.model ,float4(in.pos, 1.0)));
  out.norm = in.norm;
  out.uv = in.uv;
  return out;
}

[shader("fragment")]
float4 fragMain(VertexOutput in) :SV_Target {
  return texture.Sample(in.uv) * pc.color;
}
