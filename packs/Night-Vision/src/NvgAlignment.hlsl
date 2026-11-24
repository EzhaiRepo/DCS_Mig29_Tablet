// First in-cockpit alignment test. The calibration signal is scene depth.
// Work in the same per-view UVs as DCS's existing NVD blur and depth pass.
float MiGTabletViewDistance(int2 pixel, uint2 size)
{
    pixel = clamp(pixel, int2(0, 0), int2(size) - 1);
    float depth = DepthMap.Load(int3(pixel, 0)).r;
    float2 uv = (float2(pixel) + 0.5) / float2(size);
    float2 ndc = uv * float2(2, -2) + float2(-1, 1);
    float4 view = mul(float4(ndc, depth, 1), gProjInv);
    if (abs(view.w) < 1e-7) return 1e9;
    return abs(view.z / view.w);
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
    float center = MiGTabletViewDistance(p, size);
    if (center < 12 || center > 150) return 0;

    float farthest = max(
        max(MiGTabletViewDistance(p + int2(-1, 0), size),
            MiGTabletViewDistance(p + int2(1, 0), size)),
        max(MiGTabletViewDistance(p + int2(0, -1), size),
            MiGTabletViewDistance(p + int2(0, 1), size)));
    return smoothstep(max(3.0, center * 0.12), max(5.0, center * 0.20), farthest - center);
}
