// First in-cockpit alignment test. The calibration signal is scene depth.
// Work in the same per-view UVs as DCS's existing NVD blur and depth pass.
float3 MiGTabletViewPosition(int2 pixel, uint2 size)
{
    pixel = clamp(pixel, int2(0, 0), int2(size) - 1);
    float depth = DepthMap.Load(int3(pixel, 0)).r;
    float2 uv = (float2(pixel) + 0.5) / float2(size);
    float2 ndc = uv * float2(2, -2) + float2(-1, 1);
    float4 view = mul(float4(ndc, depth, 1), gProjInv);
    if (abs(view.w) < 1e-7) return float3(0, 0, 1e9);
    return view.xyz / view.w;
}

// Use a single pixel on the nearer side. Neighbour taps determine line
// coverage only; there is no displacement of the NVG or calibration image.
float MiGTabletAlignmentRim(float2 projPos)
{
    uint width, height;
    DepthMap.GetDimensions(width, height);
    if (width < 3 || height < 3) return 0;
    uint2 size = uint2(width, height);
    float2 uv = projPos * float2(0.5, -0.5) + 0.5;
    int2 p = int2(uv * float2(size));
    float3 position = MiGTabletViewPosition(p, size);
    float center = abs(position.z);
    // Radial cutoff in metres, including at the edge of the tube.
    const float maxRange = 5.0 * 1852.0;
    if (center < 12 || dot(position, position) > maxRange * maxRange) return 0;

    float farthest = max(
        max(abs(MiGTabletViewPosition(p + int2(-1, 0), size).z),
            abs(MiGTabletViewPosition(p + int2(1, 0), size).z)),
        max(abs(MiGTabletViewPosition(p + int2(0, -1), size).z),
            abs(MiGTabletViewPosition(p + int2(0, 1), size).z)));
    return smoothstep(max(3.0, center * 0.12), max(5.0, center * 0.20), farthest - center);
}
