
fragment float4 landscape(float4 at [[position]], constant View &view [[buffer(0)]]) {
    int n = view.samples;
    float2 place = at.xy + view.tile - 0.5 + (float2(view.sample % n, view.sample / n) + 0.5) / n, uv = (place * 2 - view.size) / view.size.y;
    uv.y = -uv.y;
    uv *= 0.625;
    float solid = 0;
    float3 c = view.scene == 0 ? ridgeline(uv, solid) : view.scene == 1 ? shallows(uv, solid) : view.scene == 2 ? dune(uv, solid)
        : view.scene == 3 ? canopy(uv, solid) : view.scene == 4 ? citrus(uv, solid) : windowlight(uv, solid);
    return float4(view.mask ? float3(solid) : film(c), 1);
}
