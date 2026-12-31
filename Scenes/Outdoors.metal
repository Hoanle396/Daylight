#include <metal_stdlib>
using namespace metal;

// The landscapes behind Daylight's themes, worked out ray by ray. These are rendered once,
// by render.swift, into the pictures the app ships with.

struct View { float2 size; float2 tile; int scene; int samples; int mask; int sample; };

vertex float4 corner(uint id [[vertex_id]]) { return float4(float2(id & 1, id >> 1) * 2 - 1, 0, 1); }

static float h11(float n) { return fract(sin(n * 127.1) * 43758.5453); }
static float h21(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float2 h22(float2 p) { return float2(h21(p), h21(p + 17.17)); }
static float vn(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6 - 15) + 10); return mix(mix(h21(i), h21(i + float2(1, 0)), f.x), mix(h21(i + float2(0, 1)), h21(i + 1), f.x), f.y); }
static float vn3(float3 p) { float i = floor(p.z), f = fract(p.z); f = f * f * (3 - 2 * f); return mix(vn(p.xy + i * float2(37.1, 17.7)), vn(p.xy + (i + 1) * float2(37.1, 17.7)), f); }
static float fbm(float2 p, int n) { float s = 0, a = 0.5; for (int i = 0; i < n; i++) { s += a * vn(p); p = float2(0.8 * p.x - 0.6 * p.y, 0.6 * p.x + 0.8 * p.y) * 2.03 + 7.1; a *= 0.5; } return s; }
static float3 film(float3 x) { x = max(x, 0.0); return pow(saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)), 1 / 2.2); }
static float2x2 turn(float a) { float c = cos(a), s = sin(a); return float2x2(float2(c, -s), float2(s, c)); }
static float capsule(float3 p, float3 a, float3 b, float ra, float rb) { float3 pa = p - a, ba = b - a; float h = saturate(dot(pa, ba) / dot(ba, ba)); return length(pa - ba * h) - mix(ra, rb, h); }

struct Hit { float t; float3 color; float3 n; float gloss; float thin; };

static float3 clouds(float3 rd, float3 sky, float3 lit, float3 dark, float cover, float2 drift) {
    if (rd.y < 0.01) return sky;
    float2 p = rd.xz / (rd.y + 0.10) * 0.9 + drift;
    float d = fbm(p * 1.4 + 0.5 * fbm(p * 2.0, 4), 6), e = fbm((p + float2(-0.10, 0.06)) * 1.4 + 0.5 * fbm((p + float2(-0.10, 0.06)) * 2.0, 4), 6);
    float body = smoothstep(cover, cover + 0.26, d), edge = saturate((d - e) * 5 + 0.55);
    return mix(sky, mix(dark, lit, edge), body * smoothstep(0.02, 0.16, rd.y) * 0.92);
}

// ---------------------------------------------------------------- Palms

/// Added to the distance to a sphere drawn round something to skip it quickly. When looking for
/// shadows it is large, so that only the thing itself ever casts one.
#define SKIP(d) ((d) + (shade ? 4.0 : 0.0))

/// A palm at the origin: a leaning trunk, and fronds that arch over and hang.
/// `kind` comes back 0 for trunk, 1 for frond, 2 for nuts.
static float palm(float3 p, float seed, float height, float lean, thread float &kind, thread float &along, bool shade = false) {
    float bound = length(p - float3(lean * 0.5, height * 0.55, 0)) - height * 0.95;
    if (bound > 1.0) return SKIP(bound);
    float y = clamp(p.y, 0.0, height), f = y / height;
    float3 c = float3(lean * f * f, y, 0.25 * lean * f * f * sin(seed * 9));
    float girth = mix(0.19, 0.095, sqrt(f)) + 0.10 * exp(-y * 3.5) + 0.010 * abs(sin(y * 17));
    float d = (length(p - c) - girth) * 0.8;
    kind = 0; along = y;
    float3 top = float3(lean, height, 0.25 * lean * sin(seed * 9)), q = p - top;
    float crown = length(q) - 2.7;
    if (crown > 0.4) return min(d, SKIP(crown));
    for (int i = 0; i < 3; i++) { float a = i * 2.1 + seed; float n = length(q - float3(cos(a) * 0.16, -0.16, sin(a) * 0.16)) - 0.105; if (n < d) { d = n; kind = 2; } }
    const int count = 13;
    for (int i = 0; i < count; i++) {
        float r = h11(seed + i * 3.7), a = (i + 0.5 * r) / count * 6.2832 * 1.618 * 3 + seed, rise = mix(0.95, -0.10, fract(i * 0.381 + r * 0.2)), length_ = 1.95 + 0.5 * r;
        float2 dir = float2(cos(a), sin(a));
        float x = dot(q.xz, dir), z = dot(q.xz, float2(-dir.y, dir.x));
        if (x < -0.05 || x > length_ || abs(z) > 0.62) continue;
        float t = x / length_, droop = rise * x - (0.30 + 0.22 * rise) * x * x;
        // Leaflets hang from the rib like the teeth of a comb, longest in the middle.
        float half_ = 0.50 * pow(sin(min(1.0, t * 0.94 + 0.05) * 3.1416), 0.65) * (1 - 0.35 * t), hang = 0.55 * abs(z) + 0.55 * z * z;
        float comb = abs(fract((x + abs(z) * 0.62) * 13.0 + r) - 0.5) * 2, gap = smoothstep(0.30, 0.95, abs(z) / max(half_, 0.01)) * 0.85;
        float sheet = abs(q.y - droop + hang) * 0.62 - 0.010, edge = (abs(z) - half_) * 0.8, teeth = (comb - (1 - gap)) * 0.030;
        float leaf = max(max(sheet, edge), abs(z) > 0.04 ? teeth : -1.0);
        float rib = length(float2(q.y - droop, z)) * 0.8 - 0.020 * (1 - t);
        leaf = min(leaf, rib);
        if (leaf < d) { d = leaf; kind = 1; along = t; }
    }
    return d * 0.85;
}

// ---------------------------------------------------------------- Ridgeline

static float mountain(float2 p, int octaves) {
    float a = 0, b = 1;
    float2 d = 0, q = p * 0.115 + float2(3.1, 8.6);
    for (int i = 0; i < octaves; i++) {
        float2 e = float2(0.01, 0);
        float n = vn(q);
        d += float2(vn(q + e.xy) - n, vn(q + e.yx) - n) / e.x;
        a += b * n / (1 + dot(d, d));
        b *= 0.49;
        q = float2(1.6 * q.x - 1.2 * q.y, 1.2 * q.x + 1.6 * q.y);
    }
    // A valley runs away from the camera, and the great peaks close it off.
    float valley = smoothstep(1.2, 9.0, abs(p.x - 1.4 * sin(p.y * 0.16)) + 0.10 * p.y - 1.0);
    float far = smoothstep(10.0, 34.0, p.y);
    return a * (0.35 + 6.2 * valley * (0.35 + 0.65 * far) + 5.0 * far * smoothstep(16.0, 40.0, p.y)) - 0.55;
}

static float pine(float3 p, float h, float seed) {
    float y = p.y / h;
    if (y > 1.05) return length(p - float3(0, h, 0));
    float a = atan2(p.z, p.x), tier = fract(-y * 8.5 + 0.12 * sin(a * 3 + seed));
    float r = h * 0.235 * pow(max(0.0, 1 - y), 0.86) * (0.60 + 0.46 * tier) * (1 + 0.16 * sin(a * 7 + seed * 5 + floor(y * 8.5) * 2.4)) * smoothstep(0.02, 0.14, y);
    float d = (length(p.xz) - r) * 0.50;
    return min(max(d, -p.y), max(length(p.xz) - 0.018 * h, abs(p.y - 0.1 * h) - 0.12 * h));
}

static float pines(float3 p, thread float &seed) {
    float best = 1e3;
    const float cell = 0.42;
    float2 id = floor(p.xz / cell);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        float2 c = id + float2(i, j), r = h22(c), at = (c + 0.5 + (r - 0.5) * 0.7) * cell;
        float ground = mountain(at, 5), slope = abs(mountain(at + float2(0.25, 0), 5) - ground) * 4;
        float woods = smoothstep(0.40, 0.56, vn(at * 0.45 + 3.0) + 0.16 * r.x);
        if (woods < 0.5 || ground < 0.06 || ground > 2.5 + r.y * 0.6 || slope > 1.7) continue;
        float h = mix(0.42, 0.92, r.y), d = pine(p - float3(at.x, ground - 0.02, at.y), h, r.x * 6.28);
        if (d < best) { best = d; seed = r.x; }
    }
    return best;
}

static float3 ridgeSky(float3 rd, float3 sun) {
    float up = saturate(rd.y * 2.2);
    float3 c = mix(float3(1.00, 0.66, 0.50), float3(0.20, 0.38, 0.80), pow(up, 0.58));
    c = clouds(rd, c, float3(1.20, 0.92, 0.80), float3(0.56, 0.52, 0.74), 0.52, float2(1.7, 0.3));
    float s = saturate(dot(rd, sun));
    return c + float3(1.0, 0.62, 0.34) * (0.26 * pow(s, 9.0) + 0.60 * pow(s, 120.0)) + float3(2.2, 1.8, 1.2) * smoothstep(0.99955, 0.99975, s);
}

static float3 ridgeline(float2 uv, thread float &solid) {
    float3 ro = float3(-0.3, 1.45, -5.5), sun = normalize(float3(0.50, 0.255, 0.80)), rd = normalize(float3(uv.x, uv.y + 0.045, 1.35));
    float3 sky = ridgeSky(rd, sun);
    solid = 0;
    float t = 0.2, seed = 0, lakeAt = rd.y < 0 ? -ro.y / rd.y : 1e5;
    int what = 0;
    for (int i = 0; i < 420 && t < 75; i++) {
        float3 p = ro + rd * t;
        float ground = p.y - mountain(p.xz, t < 14 ? 8 : 6), d = ground * 0.34;
        int w = 1;
        if (t < 26 && ground < 1.1) { float s; float tree = pines(p, s); if (tree < d) { d = tree; w = 2; seed = s; } }
        if (d < 0.0007 * t) { what = w; break; }
        t += max(d, 0.0009 * t);
    }
    if (what == 0 && lakeAt > 75) return sky;
    float3 color;
    bool lake = lakeAt < t || what == 0;
    if (lake) t = lakeAt;
    float3 p = ro + rd * t;
    solid = 1;
    if (lake) {
        // The lake: still, with a breath of wind on it.
        float3 n = normalize(float3((vn(float2(p.x * 5, p.z * 16)) - 0.5) * 0.030, 1, (vn(float2(p.x * 6 + 9, p.z * 20)) - 0.5) * 0.050)), rr = reflect(rd, n);
        float3 mirrored = ridgeSky(rr, sun);
        float s = 0.05;
        for (int i = 0; i < 110 && s < 50; i++) { float3 q = p + rr * s; float d = q.y - mountain(q.xz, 6); float sd; if (s < 9 && d < 1.0) { float tr = pines(q, sd); if (tr < d * 0.42) { if (tr < 0.004) { mirrored = float3(0.030, 0.060, 0.050); break; } d = tr / 0.42; } } if (d < 0.002 * s) { mirrored = mix(float3(0.17, 0.20, 0.32), ridgeSky(rr, sun) * 0.7, saturate(s / 40)); break; } s += max(d * 0.42, 0.01); }
        float f = 0.10 + 0.90 * pow(1 - saturate(dot(n, -rd)), 4.0);
        color = mix(float3(0.030, 0.105, 0.150), mirrored, saturate(f + 0.25));
    } else {
        float e = 0.0012 * t + 0.002;
        float3 n;
        float light = 1;
        if (what == 2) {
            float s; float2 k = float2(1, -1) * 0.006;
            n = normalize(k.xyy * pines(p + k.xyy, s) + k.yyx * pines(p + k.yyx, s) + k.yxy * pines(p + k.yxy, s) + k.xxx * pines(p + k.xxx, s));
            color = mix(float3(0.020, 0.062, 0.040), float3(0.062, 0.130, 0.052), seed) * (0.75 + 0.6 * vn(p.xz * 60));
        } else {
            int o = t < 20 ? 10 : 8;
            float m = mountain(p.xz, o);
            n = normalize(float3(m - mountain(p.xz + float2(e, 0), o), e, m - mountain(p.xz + float2(0, e), o)));
            float3 rock = mix(float3(0.115, 0.105, 0.120), float3(0.270, 0.235, 0.225), fbm(p.xz * 3, 4)) * (0.70 + 0.6 * vn(float2(p.y * 9, p.x * 2)));
            float3 meadow = mix(float3(0.055, 0.110, 0.030), float3(0.150, 0.180, 0.050), vn(p.xz * 2.5));
            color = mix(rock, meadow, smoothstep(0.62, 0.86, n.y) * (1 - smoothstep(1.6, 2.9, p.y + vn(p.xz) * 0.8)));
            float snow = smoothstep(2.3, 3.6, p.y + 1.5 * (fbm(p.xz * 1.4, 4) - 0.5)) * smoothstep(0.38, 0.62, n.y);
            color = mix(color, float3(0.80, 0.86, 0.96), snow);
            // Beyond the trees that are drawn one by one, the woods go on.
            float woods = smoothstep(0.40, 0.56, vn(p.xz * 0.45 + 3.0) + 0.08) * step(0.06, p.y) * (1 - smoothstep(2.1, 2.7, p.y)) * smoothstep(0.35, 0.6, n.y) * smoothstep(20.0, 27.0, t);
            color = mix(color, float3(0.030, 0.070, 0.050) * (0.6 + 0.9 * vn(p.xz * 9)), woods);
            // Shore.
            color = mix(float3(0.16, 0.135, 0.10), color, smoothstep(0.02, 0.10, p.y));
        }
        for (float s = 0.06; s < 14; s *= 1.42) { float3 q = p + sun * s; light = min(light, saturate(0.5 + 7 * (q.y - mountain(q.xz, 5)) / s)); if (s < 1.6) { float sd; light = min(light, saturate(12 * pines(q, sd) / s + 0.15)); } }
        float wrap = what == 2 ? 0.35 : 0.0, dif = saturate((dot(n, sun) + wrap) / (1 + wrap)) * light;
        color *= dif * float3(4.4, 3.0, 2.05) + (0.55 + 0.45 * n.y) * float3(0.46, 0.60, 0.96) * 0.95 + saturate(-n.x * 0.4 + 0.2) * float3(0.26, 0.22, 0.24);
    }
    // Morning mist: thick in the valley, gone by the peaks.
    float3 haze = mix(float3(0.46, 0.54, 0.80), float3(1.05, 0.68, 0.48), pow(saturate(dot(rd, sun)), 5.0));
    float low = exp(-max(p.y, 0.0) * 1.15) * (1 - exp(-t * 0.040)) * (0.35 + 0.95 * fbm(p.xz * 0.35 + 2.0, 4)), far = 1 - exp(-pow(t * 0.0128, 1.6));
    return mix(color, haze, saturate(max(far, low * 0.80)));
}

// ---------------------------------------------------------------- Shallows

/// The beach falls away to the right. Zero is the still water line.
static float beach(float2 p) {
    float line = 1.6 + 0.55 * sin(p.y * 0.19 + 0.4) + 0.05 * p.y + 0.18 * sin(p.y * 0.63);
    float x = p.x - line, slope = x < 0 ? -x * 0.115 : -x * 0.085 - 0.004 * x * x;
    float dunes = smoothstep(-2.5, -8.0, x) * (0.55 + 0.75 * fbm(p * 0.35, 3));
    float prints = 0.012 * fbm(p * 4.2, 4) * smoothstep(0.2, -1.5, x);
    return slope + dunes + prints;
}

static float island(float2 p) { float2 q = (p - float2(26, 62)) / float2(15, 7); float r = dot(q, q); return r > 1.4 ? -1 : (1.15 - r) * 5.2 * (0.45 + 0.9 * fbm(p * 0.14, 5)); }

static float waves(float2 p, float shore) {
    float s = 0, a = 0.030, f = 0.9;
    float2 d = float2(-0.86, -0.50);
    for (int i = 0; i < 7; i++) { s += a * (pow(0.5 + 0.5 * sin(dot(p, d) * f + 1.3 * vn(p * f * 0.35 + i)), 1.7) * 2 - 1); d = turn(0.95 + i) * d; f *= 1.72; a *= 0.56; }
    return s * smoothstep(0.0, 0.7, shore);
}

constant float4 palmSpots[6] = { float4(-3.10, 5.2, 4.1, 2.0), float4(-5.0, 7.0, 4.9, 1.3), float4(-1.75, 10.6, 4.6, 2.4), float4(-6.2, 11.0, 5.6, 0.9), float4(-3.0, 16.5, 5.2, 2.0), float4(-7.2, 18.0, 5.9, 1.2) };

static float palms(float3 p, thread float &kind, thread float &along, bool shade = false) {
    float best = 1e3;
    for (int i = 0; i < 6; i++) {
        float4 s = palmSpots[i];
        float k = 0, a = 0, d = palm(p - float3(s.x, beach(s.xy) - 0.1, s.y), 1.7 + i * 2.3, s.z, s.w, k, a, shade);
        if (d < best) { best = d; kind = k; along = a; }
    }
    return best;
}

static float shrubs(float3 p, thread float &tint) {
    float best = 1e3;
    float2 id = floor(p.xz / 1.5);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        float2 c = id + float2(i, j), r = h22(c + 4), at = (c + r) * 1.5;
        float line = 1.6 + 0.55 * sin(at.y * 0.19 + 0.4) + 0.05 * at.y;
        if (at.x > line - 4.4 || r.x > 0.62 || at.y < 1.5) continue;
        float g = beach(at), size = 0.35 + 0.5 * r.y;
        float3 q = p - float3(at.x, g + size * 0.25, at.y);
        float d = length(q / float3(1.25, 0.85, 1.25)) - size;
        if (d < 0.5) d -= 0.20 * vn3(q * 5.0) + 0.09 * vn3(q * 13) + 0.05 * abs(vn3(q * 31) - 0.5) * 2;
        if (d < best) { best = d; tint = r.y; }
    }
    return best * 0.6;
}

static float3 beachSky(float3 rd, float3 sun) {
    float3 c = mix(float3(0.50, 0.80, 0.94), float3(0.050, 0.25, 0.70), pow(saturate(rd.y * 1.60), 0.55));
    c = clouds(rd, c, float3(1.25, 1.22, 1.18), float3(0.70, 0.80, 0.93), 0.50, float2(4.2, 1.1));
    float s = saturate(dot(rd, sun));
    return c + float3(1.0, 0.85, 0.6) * (0.16 * pow(s, 6.0) + 0.6 * pow(s, 90.0));
}

static float3 shallows(float2 uv, thread float &solid) {
    float3 ro = float3(0.55, 1.55, -4.2), sun = normalize(float3(-0.42, 0.66, 0.30)), rd = normalize(float3(uv.x + 0.02, uv.y + 0.035, 1.06));
    float3 sky = beachSky(rd, sun), color = sky;
    solid = 0;
    float t = 0.3, kind = 0, along = 0, tint = 0;
    int what = 0;
    for (int i = 0; i < 380 && t < 110; i++) {
        float3 p = ro + rd * t;
        float land = max(beach(p.xz), t > 30 ? island(p.xz) : -9.0), d = (p.y - land) * 0.55;
        int w = 1;
        if (t < 30) {
            float k = 0, a = 0, tr = palms(p, k, a);
            if (tr < d) { d = tr; w = 2; kind = k; along = a; }
            float s = 0, sh = shrubs(p, s);
            if (sh < d) { d = sh; w = 3; tint = s; }
        }
        float shore = -beach(p.xz);
        if (shore > -0.02 && p.y < 0.15) { float sea = (p.y - waves(p.xz, shore)) * 0.6; if (sea < d) { d = sea; w = 4; } } else if (shore > 0) d = min(d, max(p.y * 0.6, 0.02));
        if (d < 0.0006 * t) { what = w; break; }
        t += max(d, 0.0008 * t);
    }
    if (what == 0) { if (rd.y > -0.002) return sky; t = -ro.y / rd.y; what = 4; }
    float3 p = ro + rd * t, n;
    solid = 1;
    float light = 1;
    for (float s = 0.05; s < 9; s *= 1.36) { float k, a; float3 q = p + sun * s; light = min(light, saturate(0.12 + 9 * palms(q, k, a, true) / s)); float ti; if (s < 2) light = min(light, saturate(0.2 + 8 * shrubs(q, ti) / s)); }
    float3 warm = float3(3.6, 3.1, 2.35), cool = float3(0.52, 0.80, 1.10);
    if (what == 4) {
        float shore = -beach(p.xz), e = 0.004 + 0.0012 * t, w = waves(p.xz, shore);
        n = normalize(float3(w - waves(p.xz + float2(e, 0), shore), e * (1 + t * 0.05), w - waves(p.xz + float2(0, e), shore)));
        float3 rr = reflect(rd, n);
        rr.y = abs(rr.y);
        float depth = max(0.0, shore) / max(0.12, dot(n, -rd)) * 0.75, fresnel = 0.02 + 0.98 * pow(1 - saturate(dot(n, -rd)), 5.0);
        // Down to the sand and back, losing red first.
        float web = pow(1 - abs(sin(p.x * 4.1 + 2.2 * vn(p.xz * 2.6)) * cos(p.z * 3.3 + 2.4 * vn(p.xz * 2.2 + 5))), 5.0);
        float3 bed = float3(0.80, 0.66, 0.46) * (1.9 + 1.5 * web * exp(-shore * 1.2)), through = exp(-depth * float3(2.3, 0.34, 0.24));
        float3 body = bed * through * (0.35 + 0.65 * light) + float3(0.010, 0.31, 0.42) * (1 - exp(-depth * 0.85)) * 1.25;
        color = mix(body, beachSky(rr, sun), fresnel * 0.85);
        color += float3(1.0, 0.92, 0.75) * pow(saturate(dot(rr, sun)), 260.0) * 5 * light;
        // Where a wave runs up the sand it leaves lace behind.
        float run = shore * 5.2 + 0.9 * fbm(p.xz * 0.7, 3), lace = fbm(p.xz * 6.5 + 1.5 * vn(p.xz * 3), 5);
        float foam = smoothstep(0.55, 0.0, shore * 9 - 0.10 - 0.5 * vn(p.xz * 1.6)) * smoothstep(0.30, 0.52, lace);
        foam = max(foam, smoothstep(0.80, 1.0, sin(run * 2.4)) * smoothstep(0.42, 0.62, lace) * smoothstep(1.5, 0.15, shore));
        color = mix(color, float3(1.0, 1.02, 1.05) * (0.75 + 0.75 * light), saturate(foam));
    } else {
        float2 k = float2(1, -1) * (what == 2 ? 0.004 : 0.008);
        float a, b;
        if (what == 1) {
            float e = 0.003 + 0.0012 * t, m = max(beach(p.xz), island(p.xz));
            n = normalize(float3(m - max(beach(p.xz + float2(e, 0)), island(p.xz + float2(e, 0))), e, m - max(beach(p.xz + float2(0, e)), island(p.xz + float2(0, e)))));
            if (t > 32) color = mix(float3(0.050, 0.115, 0.040), float3(0.120, 0.180, 0.060), fbm(p.xz * 1.3, 4)) * (0.6 + 0.8 * vn(p.xz * 5));
            else {
                float wet = smoothstep(0.075, 0.0, beach(p.xz));
                color = mix(float3(0.42, 0.310, 0.190), float3(0.52, 0.395, 0.255), fbm(p.xz * 1.6, 3)) * (0.90 + 0.18 * vn(p.xz * 120));
                color = mix(color, color * float3(0.46, 0.43, 0.42), wet);
                color += wet * beachSky(reflect(rd, float3(0, 1, 0)), sun) * 0.10;
            }
        } else if (what == 2) {
            n = normalize(k.xyy * palms(p + k.xyy, a, b) + k.yyx * palms(p + k.yyx, a, b) + k.yxy * palms(p + k.yxy, a, b) + k.xxx * palms(p + k.xxx, a, b));
            color = kind < 0.5 ? float3(0.36, 0.27, 0.19) * (0.62 + 0.55 * abs(sin(along * 17))) : kind < 1.5 ? mix(float3(0.075, 0.190, 0.040), float3(0.250, 0.330, 0.075), along) : float3(0.24, 0.16, 0.07);
        } else {
            n = normalize(k.xyy * shrubs(p + k.xyy, a) + k.yyx * shrubs(p + k.yyx, a) + k.yxy * shrubs(p + k.yxy, a) + k.xxx * shrubs(p + k.xxx, a));
            color = mix(float3(0.050, 0.150, 0.030), float3(0.150, 0.270, 0.060), tint) * (0.40 + 1.1 * vn3(p * 34));
        }
        bool leaf = (what == 2 && kind > 0.5 && kind < 1.5) || what == 3;
        float dif = leaf ? saturate(abs(dot(n, sun)) * 0.8 + 0.22) : saturate(dot(n, sun));
        color *= warm * dif * light + cool * (0.55 + 0.45 * n.y) * 0.85 + float3(0.42, 0.33, 0.22) * saturate(0.5 - 0.5 * n.y) * 0.9;
    }
    return mix(color, float3(0.66, 0.87, 0.97), 1 - exp(-pow(t * 0.0088, 1.7)));
}

// ---------------------------------------------------------------- Dune

static float sand(float2 p, bool fine) {
    float s = 0;
    // Three trains of dunes, each with a long windward side and a short steep lee.
    for (int i = 0; i < 3; i++) {
        float2 q = turn(0.35 + i * 0.55) * p * (0.125 + 0.075 * i) + float2(i * 3.7, i * 1.9);
        q.x += 0.75 * vn(q * 0.9 + 4) + 0.28 * sin(q.y * 1.1 + i);
        float f = fract(q.x), profile = f < 0.72 ? smoothstep(0.0, 1.0, f / 0.72) : 1 - smoothstep(0.0, 1.0, (f - 0.72) / 0.28);
        s += profile * (1.55 - 0.45 * i) * (0.35 + 0.9 * vn(q * float2(0.4, 0.5) + 8));
    }
    // The oasis lies in a hollow.
    float2 o = (p - float2(4.6, 13.5)) / float2(5.0, 3.6);
    s = mix(-0.30, s, smoothstep(0.45, 1.9, length(o)));
    float2 way = float2(4.6, 13.5) - float2(0, -4), from = p - float2(0, -4);
    float beside = length(from - way * saturate(dot(from, way) / dot(way, way)));
    s *= mix(0.30, 1.0, smoothstep(0.8, 5.0, beside));
    if (fine) s += 0.0075 * sin((p.x * 0.85 + p.y * 0.55 + 0.5 * vn(p * 0.8)) * 34 + 5 * vn(p * 1.3)) * (0.4 + 0.6 * vn(p * 0.5));
    return s;
}

constant float4 oasis[9] = { float4(2.0, 12.4, 3.3, 0.7), float4(2.9, 14.6, 3.9, -0.5), float4(4.4, 16.0, 3.5, 0.5), float4(6.3, 15.7, 4.2, -0.7), float4(7.7, 14.2, 3.4, 0.6), float4(8.1, 12.1, 3.0, -0.4), float4(1.2, 14.0, 2.7, 0.5), float4(5.4, 16.9, 3.0, 0.3), float4(7.0, 16.6, 2.6, 0.5) };

static float oasisPalms(float3 p, thread float &kind, thread float &along, bool shade = false) {
    float bound = length(p - float3(4.7, 2.2, 14.4)) - 6.6;
    if (bound > 1) return SKIP(bound);
    float best = 1e3;
    for (int i = 0; i < 9; i++) { float4 s = oasis[i]; float k = 0, a = 0, d = palm((p - float3(s.x, sand(s.xy, false) - 0.05, s.y)), 0.9 + i * 1.9, s.z, s.w, k, a, shade); if (d < best) { best = d; kind = k; along = a; } }
    return best;
}

static float reeds(float3 p, thread float &tint) {
    float2 o = (p.xz - float2(4.6, 13.5)) / float2(5.0, 3.6);
    float ring = length(o);
    if (ring > 1.25) return (ring - 1.2) * 3;
    float best = 1e3;
    float2 id = floor(p.xz / 0.5);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        float2 c = id + float2(i, j), r = h22(c + 9), at = (c + r) * 0.5, u = (at - float2(4.6, 13.5)) / float2(5.0, 3.6);
        float l = length(u);
        if (l < 0.52 || l > 0.98 || r.x > 0.70) continue;
        float size = 0.10 + 0.24 * r.y;
        float3 q = p - float3(at.x, sand(at, false) + size * 0.35, at.y);
        float d = length(q / float3(1, 1.15, 1)) - size;
        if (d < 0.3) d -= 0.13 * vn3(q * float3(13, 5, 13));
        if (d < best) { best = d; tint = r.y; }
    }
    return best * 0.6;
}

static float3 duskSky(float3 rd, float3 sun) {
    float up = saturate(rd.y * 1.9);
    float3 c = mix(float3(1.15, 0.47, 0.24), mix(float3(0.80, 0.34, 0.42), float3(0.20, 0.19, 0.52), smoothstep(0.25, 1.0, up)), smoothstep(0.0, 0.45, up));
    float2 p = rd.xz / (rd.y + 0.12);
    float streak = smoothstep(0.50, 0.80, fbm(float2(p.x * 0.55, p.y * 2.2) + 3, 5));
    c = mix(c, float3(1.25, 0.56, 0.38), streak * smoothstep(0.02, 0.25, rd.y) * 0.62);
    float s = saturate(dot(rd, sun));
    return c + float3(1.0, 0.50, 0.22) * (0.35 * pow(s, 5.0) + 0.5 * pow(s, 45.0)) + float3(2.4, 1.8, 1.1) * smoothstep(0.9985, 0.9991, s);
}

static float3 dune(float2 uv, thread float &solid) {
    float3 ro = float3(0, 3.05, -4), sun = normalize(float3(-0.46, 0.235, 0.78)), rd = normalize(float3(uv.x + 0.02, uv.y - 0.070, 1.22));
    float3 sky = duskSky(rd, sun), color;
    solid = 0;
    float t = 0.2, kind = 0, along = 0, tint = 0;
    int what = 0;
    for (int i = 0; i < 360 && t < 95; i++) {
        float3 p = ro + rd * t;
        float d = (p.y - sand(p.xz, false)) * 0.50;
        int w = 1;
        if (t < 34) {
            float k = 0, a = 0, tr = oasisPalms(p, k, a), s = 0, r = reeds(p, s);
            if (tr < d) { d = tr; w = 2; kind = k; along = a; }
            if (r < d) { d = r; w = 3; tint = s; }
        }
        if (d < 0.0006 * t) { what = w; break; }
        t += max(d, 0.0008 * t);
    }
    // The pool, wherever the hollow dips below its level.
    float pool = rd.y < 0 ? (-0.14 - ro.y) / rd.y : 1e5;
    float2 where_ = (ro + rd * pool).xz;
    bool wet = pool < t + 0.02 && length((where_ - float2(4.6, 13.5)) / float2(5.0, 3.6)) < 0.8;
    if (what == 0 && !wet) return sky;
    solid = 1;
    if (wet) t = pool;
    float3 p = ro + rd * t, n;
    if (wet) {
        n = normalize(float3((vn(p.xz * float2(7, 22)) - 0.5) * 0.035, 1, (vn(p.xz * float2(8, 26) + 4) - 0.5) * 0.05));
        float3 rr = reflect(rd, n);
        color = duskSky(rr, sun);
        float s = 0.05;
        for (int i = 0; i < 90 && s < 22; i++) { float3 q = p + rr * s; float k = 0, a = 0, d = oasisPalms(q, k, a), g = (q.y - sand(q.xz, false)) * 0.5; if (d < 0.004 * s + 0.002) { color = float3(0.050, 0.060, 0.030); break; } if (g < 0.002) { color = float3(0.55, 0.26, 0.18); break; } s += max(min(d, g), 0.012); }
        color = mix(float3(0.05, 0.16, 0.19), color, 0.74);
    } else {
        float light = 1;
        for (float s = 0.05; s < 16; s *= 1.36) { float3 q = p + sun * s; light = min(light, saturate(0.5 + 8 * (q.y - sand(q.xz, false)) / s)); float k, a; light = min(light, saturate(0.15 + 9 * oasisPalms(q, k, a, true) / s)); }
        float2 k = float2(1, -1) * 0.004;
        float a, b;
        if (what == 1) {
            float e = 0.0025 + 0.0008 * t;
            bool fine = t < 26;
            float m = sand(p.xz, fine);
            n = normalize(float3(m - sand(p.xz + float2(e, 0), fine), e, m - sand(p.xz + float2(0, e), fine)));
            color = mix(float3(0.62, 0.27, 0.115), float3(0.76, 0.375, 0.175), fbm(p.xz * 0.6, 3)) * (0.93 + 0.12 * vn(p.xz * 150));
            float green = 1 - smoothstep(0.72, 1.05, length((p.xz - float2(4.6, 13.5)) / float2(5.0, 3.6)) + 0.25 * (vn(p.xz * 2) - 0.5));
            color = mix(color, float3(0.130, 0.170, 0.050) * (0.6 + 0.8 * vn(p.xz * 14)), green * 0.85);
        } else if (what == 2) {
            n = normalize(k.xyy * oasisPalms(p + k.xyy, a, b) + k.yyx * oasisPalms(p + k.yyx, a, b) + k.yxy * oasisPalms(p + k.yxy, a, b) + k.xxx * oasisPalms(p + k.xxx, a, b));
            color = kind < 0.5 ? float3(0.27, 0.17, 0.11) * (0.6 + 0.5 * abs(sin(along * 17))) : kind < 1.5 ? mix(float3(0.080, 0.150, 0.045), float3(0.230, 0.250, 0.070), along) : float3(0.42, 0.19, 0.05);
        } else {
            n = normalize(k.xyy * reeds(p + k.xyy, a) + k.yyx * reeds(p + k.yyx, a) + k.yxy * reeds(p + k.yxy, a) + k.xxx * reeds(p + k.xxx, a));
            color = mix(float3(0.075, 0.135, 0.035), float3(0.200, 0.220, 0.060), tint) * (0.6 + 0.8 * vn3(p * 24));
        }
        bool leaf = what == 3 || (what == 2 && kind > 0.5);
        float dif = leaf ? saturate(abs(dot(n, sun)) * 0.75 + 0.25) : saturate(dot(n, sun));
        color *= float3(5.0, 2.95, 1.75) * dif * light + float3(0.56, 0.42, 0.70) * (0.55 + 0.45 * n.y) * 0.85;
    }
    float3 haze = mix(float3(0.78, 0.37, 0.34), float3(1.25, 0.56, 0.28), pow(saturate(dot(rd, sun)), 4.0));
    return mix(color, haze, 1 - exp(-pow(t * 0.0108, 1.7)));
}

// ---------------------------------------------------------------- Canopy

static float floorAt(float2 p) {
    float path = smoothstep(0.35, 1.5, abs(p.x - 0.55 * sin(p.y * 0.33 + 0.4) - 0.1));
    return 0.34 * path * (0.4 + fbm(p * 0.55, 3)) + 0.05 * fbm(p * 2.6, 3) + 0.016 * p.y;
}

static float trunks(float3 p, thread float &seed) {
    float best = 1e3;
    float2 id = floor(p.xz / 2.6);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        float2 c = id + float2(i, j), r = h22(c + 2), at = (c + 0.5 + (r - 0.5) * 0.62) * 2.6;
        // Nobody plants a tree in the path.
        if (abs(at.x - 0.55 * sin(at.y * 0.33 + 0.4) - 0.1) < 0.95 || at.y < -1.2) continue;
        float radius = mix(0.13, 0.34, r.y * r.y);
        float3 q = p - float3(at.x + 0.05 * (r.x - 0.5) * p.y, floorAt(at), at.y);
        float a = atan2(q.z, q.x), flare = 0.34 * radius * exp(-max(q.y, 0.0) * 2.4) * (1.6 + sin(a * 5 + r.x * 9));
        float bark = 0.020 * abs(sin(a * 11 + 2.2 * vn(float2(a * 2, q.y * 1.1)) + r.x * 7)) + 0.014 * vn(float2(a * 9, q.y * 5));
        float d = (length(q.xz) - radius * (1 - 0.018 * q.y) - flare - bark) * 0.7;
        if (d < best) { best = d; seed = r.x; }
    }
    return best;
}

static float ferns(float3 p, thread float &tint) {
    float best = 1e3;
    float2 id = floor(p.xz / 0.72);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        float2 c = id + float2(i, j), r = h22(c + 31), at = (c + 0.5 + (r - 0.5) * 0.7) * 0.72;
        float away = abs(at.x - 0.55 * sin(at.y * 0.33 + 0.4) - 0.1);
        if (away < 0.72 || r.x > 0.78) continue;
        float size = mix(0.26, 0.52, r.y);
        float3 q = (p - float3(at.x, floorAt(at), at.y)) / size;
        if (length(q - float3(0, 0.4, 0)) > 1.35) { best = min(best, (length(q - float3(0, 0.4, 0)) - 1.2) * size); continue; }
        for (int f = 0; f < 9; f++) {
            float a = f * 0.698 + r.x * 6.28;
            float2 dir = float2(cos(a), sin(a));
            float x = dot(q.xz, dir), z = dot(q.xz, float2(-dir.y, dir.x));
            if (x < 0.02 || x > 1.0 || abs(z) > 0.28) continue;
            float arch = 1.15 * x - 0.95 * x * x, half_ = 0.21 * sin(min(1.0, x * 0.92 + 0.08) * 3.1416), comb = abs(fract((x - abs(z) * 0.5) * 15) - 0.5) * 2;
            float leaf = max(max(abs(q.y - arch + 0.35 * abs(z)) * 0.6 - 0.010, abs(z) - half_), abs(z) > 0.014 ? (comb - 0.72) * 0.030 : -1.0);
            if (leaf * size < best) { best = leaf * size; tint = r.y * 0.6 + x * 0.4; }
        }
    }
    return best * 0.8;
}

/// How much sun gets through the leaves above a point.
static float gaps(float3 p, float3 sun) {
    float2 q = p.xz - sun.xz / sun.y * p.y;
    return smoothstep(0.46, 0.66, fbm(q * 0.85 + 5.0, 4)) * 0.9 + 0.1 * smoothstep(0.5, 0.7, vn(q * 5));
}

static float3 canopy(float2 uv, thread float &solid) {
    float3 ro = float3(0.15, 1.22, -3.6), sun = normalize(float3(0.42, 0.80, 0.62)), rd = normalize(float3(uv.x, uv.y + 0.10, 1.12)), color;
    solid = 0;
    // Beyond the trunks everything dissolves into lit leaves.
    float leaves = fbm(rd.xy * 7 + 2, 5), bright = pow(saturate(dot(rd, normalize(float3(0.16, 0.30, 1)))), 7.0);
    float3 beyond = mix(float3(0.050, 0.150, 0.025), float3(0.330, 0.560, 0.110), leaves) * (0.60 + 2.2 * bright);
    float t = 0.15, seed = 0, tint = 0;
    int what = 0;
    for (int i = 0; i < 260 && t < 30; i++) {
        float3 p = ro + rd * t;
        float d = (p.y - floorAt(p.xz)) * 0.7;
        int w = 1;
        float s = 0, tr = trunks(p, s);
        if (tr < d) { d = tr; w = 2; seed = s; }
        if (t < 13 && p.y < 1.4) { float f = 0, fe = ferns(p, f); if (fe < d) { d = fe; w = 3; tint = f; } }
        if (d < 0.0008 * t) { what = w; break; }
        t += max(d, 0.0010 * t);
    }
    float reach = min(t, 30.0);
    if (what == 0) color = beyond;
    else {
        float3 p = ro + rd * t, n;
        solid = 1;
        float a, light = gaps(p, sun);
        for (float s = 0.05; s < 5; s *= 1.5) { float3 q = p + sun * s; light *= saturate(0.2 + 9 * trunks(q, a) / s); if (s < 0.7) light *= saturate(0.35 + 8 * ferns(q, a) / s); }
        float2 k = float2(1, -1) * 0.004;
        if (what == 1) {
            float e = 0.004 + 0.001 * t, m = floorAt(p.xz);
            n = normalize(float3(m - floorAt(p.xz + float2(e, 0)), e, m - floorAt(p.xz + float2(0, e))));
            float path = 1 - smoothstep(0.25, 0.75, abs(p.x - 0.55 * sin(p.z * 0.33 + 0.4) - 0.1) + 0.25 * (vn(p.xz * 3) - 0.5));
            float3 moss = mix(float3(0.050, 0.120, 0.018), float3(0.170, 0.270, 0.045), fbm(p.xz * 3, 4)) * (0.55 + 0.9 * vn(p.xz * 40)), earth = mix(float3(0.17, 0.105, 0.055), float3(0.30, 0.19, 0.10), vn(p.xz * 9)) * (0.6 + 0.8 * vn(p.xz * 34));
            float litter = smoothstep(0.72, 0.80, vn(p.xz * 13));
            color = mix(mix(moss, earth, path), float3(0.42, 0.24, 0.07), litter * (0.25 + 0.5 * path));
        } else if (what == 2) {
            n = normalize(k.xyy * trunks(p + k.xyy, a) + k.yyx * trunks(p + k.yyx, a) + k.yxy * trunks(p + k.yxy, a) + k.xxx * trunks(p + k.xxx, a));
            float3 bark = mix(float3(0.115, 0.078, 0.050), float3(0.260, 0.185, 0.125), vn(float2(p.x * 22 + p.z * 17, p.y * 3.5)));
            float moss = smoothstep(0.35, 0.75, fbm(float2(p.x + p.z, p.y * 0.7) * 2.6, 4) + 0.40 * exp(-p.y * 0.9) - 0.22 * n.x);
            color = mix(bark, float3(0.120, 0.210, 0.035) * (0.6 + 0.8 * vn3(p * 30)), moss * 0.88);
        } else {
            n = normalize(k.xyy * ferns(p + k.xyy, a) + k.yyx * ferns(p + k.yyx, a) + k.yxy * ferns(p + k.yxy, a) + k.xxx * ferns(p + k.xxx, a));
            color = mix(float3(0.055, 0.155, 0.020), float3(0.230, 0.400, 0.060), tint);
        }
        float dif = what == 3 ? saturate(abs(dot(n, sun)) * 0.8 + 0.25) : saturate(dot(n, sun));
        color *= float3(5.6, 4.7, 2.6) * dif * light + float3(0.62, 0.92, 0.46) * (0.55 + 0.45 * n.y) * 0.80 + float3(0.9, 1.0, 0.6) * saturate(n.z * -0.2 + 0.1);
    }
    // Boughs overhead, in three layers, the lowest nearest.
    for (int i = 2; i >= 0; i--) {
        float up = 3.3 + 1.15 * i, far = (up - ro.y) / max(rd.y, 0.001);
        if (rd.y < 0.02 || far > reach || far > 26) continue;
        float2 q = (ro + rd * far).xz + i * 7.3;
        float mass = fbm(q * 0.62 + 3.0, 3) + 0.34 * (vn(q * 5.5) - 0.5) + 0.20 * (vn(q * 13) - 0.5), leaf = smoothstep(0.47, 0.51, mass);
        float glow = gaps(ro + rd * far, sun) * 0.7 + 0.5 * vn(q * 9);
        float3 green = mix(float3(0.030, 0.105, 0.012), float3(0.420, 0.640, 0.085), saturate(glow * 0.9)) * (0.75 + 0.6 * bright);
        green = mix(green, mix(float3(0.22, 0.42, 0.12), float3(0.95, 1.05, 0.48), bright), 1 - exp(-pow(far * 0.040, 1.6)));
        color = mix(color, green, leaf * smoothstep(26.0, 17.0, far));
    }
    // Shafts of sun through the haze, and the haze itself, greener with distance.
    float shafts = 0;
    const int steps = 34;
    float jitter = h21(uv * 913.7);
    for (int i = 0; i < steps; i++) { float3 q = ro + rd * reach * (i + jitter) / steps; shafts += gaps(q, sun) * exp(-q.y * 0.10); }
    shafts *= reach / steps;
    color = mix(color, mix(float3(0.22, 0.42, 0.12), float3(0.95, 1.05, 0.48), bright), 1 - exp(-pow(reach * 0.043, 1.6)));
    return color + float3(1.0, 0.92, 0.52) * shafts * 0.050 * (0.5 + 1.7 * pow(saturate(dot(rd, sun)), 2.0));
}
