//
//  Shaders.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/12/26.
//


//
//  ShadersEmu.metal
//  PixelEmu
//
//  Created by Anne Castrillon on 7/19/25.
//

#include <metal_stdlib>
using namespace metal;

struct VertexEmuIn {
    float2 position [[attribute(0)]];
    float2 uv       [[attribute(1)]];
};

struct VertexEmuOut {
    float4 position [[position]];
    float2 uv;
};

vertex VertexEmuOut vertex_emu_main(uint vid [[vertex_id]],
                               const device VertexEmuIn* verts [[buffer(0)]]) {
    VertexEmuOut out;
    out.position = float4(verts[vid].position, 0.0, 1.0);
    out.uv = verts[vid].uv;
    return out;
};

fragment float4 fragment_emu_main(VertexEmuOut in [[stage_in]],
                               texture2d<float> tex [[texture(0)]]) {
    constexpr sampler s(address::clamp_to_edge, filter::nearest);
    return tex.sample(s, in.uv);
};
