struct VSInput {
  float2 in_pos;
  float3 in_color;
};

struct VertexOutput {
  float4 pos : SV_Position;
  float3 color;
};

[shader("vertex")]
VertexOutput vertMain(VSInput in) {
  VertexOutput out;
  out.pos = float4(in.in_pos, 0.0, 1.0);
  out.color = in.in_color;
  return out;
}

[shader("fragment")]
float4 fragMain(VertexOutput in) :SV_Target {
  float3 color = in.color;
  return float4(color, 1.0);
}
