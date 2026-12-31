
// ---------------------------------------------------------------- Shared by the close scenes

/// A leaf lying along x from the origin, folded a little along its rib and curling down at the tip.
static float leafAt(float3 p, float length_, float width, float curl, bool shade = false) {
    float t = p.x / length_;
    float3 c = p - float3(length_ * 0.5, 0, 0);
    float bound = length(c) - length_ * 0.62;
    if (bound > 0.25 * length_) return SKIP(bound);
    float x = clamp(t, 0.0, 1.0), half_ = width * pow(sin(3.14159 * pow(x, 0.80)), 0.85) + 0.002;
    float y = p.y + curl * x * x - 0.30 * abs(p.z) - 0.10 * width * sin(t * 9) * abs(p.z) / max(half_, 0.01);
    float edge = max(abs(p.z) - half_, abs(t - 0.5) * length_ - 0.5 * length_);
    return max(abs(y) - 0.006, edge) * 0.55;
}

// ---------------------------------------------------------------- Citrus

struct Fruit { float d; int what; float3 local; float id; };

static float3x3 aim(float yaw, float pitch, float roll) {
    float cy = cos(yaw), sy = sin(yaw), cp = cos(pitch), sp = sin(pitch), cr = cos(roll), sr = sin(roll);
    float3 x = float3(cy * cp, sp, sy * cp), y0 = float3(-cy * sp, cp, -sy * sp), z0 = cross(x, y0);
    return float3x3(x, y0 * cr + z0 * sr, z0 * cr - y0 * sr);
}

constant float3 boughs[8] = { float3(-3.4, 1.95, 0.5), float3(-1.9, 1.40, 0.15), float3(-0.55, 1.12, -0.10), float3(0.9, 1.25, 0.10), float3(2.1, 0.95, 0.0), float3(3.4, 1.20, 0.4), float3(-2.6, 0.25, 0.7), float3(2.9, -0.35, 0.6) };
constant float4 oranges[9] = { float4(-2.05, 0.42, 0.05, 0.56), float4(-0.92, 0.18, -0.25, 0.60), float4(0.42, 0.34, 0.00, 0.55), float4(1.62, 0.02, -0.18, 0.62), float4(2.72, 0.30, 0.25, 0.53), float4(-3.05, -0.55, 0.55, 0.55), float4(0.95, -0.92, 0.35, 0.50), float4(-1.72, -0.98, 0.45, 0.52), float4(2.60, -1.10, 0.50, 0.50) };

/// Where on the boughs each one hangs.
constant float3 hung[9] = { float3(-1.95, 1.42, 0.15), float3(-0.80, 1.18, -0.06), float3(0.50, 1.21, 0.05), float3(1.55, 1.10, 0.05), float3(2.75, 1.08, 0.20), float3(-2.62, 0.30, 0.68), float3(1.02, 1.24, 0.10), float3(-1.80, 1.36, 0.14), float3(2.72, -0.05, 0.50) };

static Fruit grove(float3 p, bool shade = false) {
    Fruit best = { 1e3, 0, p, 0 };
    for (int i = 0; i < 9; i++) {
        float3 q = p - oranges[i].xyz;
        float r = oranges[i].w, far = length(q) - r;
        float d = far;
        if (far < 0.1) { float3 n = normalize(q); d += 0.030 * exp(-pow(length(q.xz) / (0.16 * r), 2.0)) * step(0.0, q.y) + 0.0045 * vn3(n * 34) + 0.010 * vn3(n * 3 + i); }
        if (d < best.d) best = { d, 1, q / r, float(i) };
        // The star it hangs from.
        float3 s = q - float3(0, r * 0.965, 0);
        float a = atan2(s.z, s.x), star = max(length(s.xz) - 0.085 * (0.62 + 0.38 * cos(a * 5)), abs(s.y) - 0.016) * 0.7;
        float3 to = hung[i] - oranges[i].xyz - float3(0, r * 0.965, 0), half_ = to * 0.5 + float3(0.05 * sin(i * 3.0), 0, -0.05);
        star = min(star, min(capsule(s, float3(0), half_, 0.017, 0.018), capsule(s, half_, to, 0.018, 0.026)));
        if (star < best.d) best = { star, 3, s, float(i) };
    }
    for (int i = 0; i < 5; i++) { float d = capsule(p, boughs[i], boughs[i + 1], 0.066 - 0.006 * i, 0.060 - 0.006 * i) - 0.010 * vn3(p * 9); if (d < best.d) best = { d, 2, p, float(i) }; }
    { float d = min(capsule(p, boughs[1], boughs[6], 0.045, 0.030), capsule(p, boughs[4], boughs[7], 0.045, 0.030)); if (d < best.d) best = { d, 2, p, 9 }; }
    // Leaves in sprays along the boughs.
    for (int i = 0; i < 74; i++) {
        float a = h11(i * 1.7 + 0.3), b = h11(i * 2.9 + 1.1), c = h11(i * 5.3 + 2.7), e = h11(i * 7.1 + 3.9), along = a * 4.999;
        int k = int(along);
        // Some grow from the stems, close over the fruit.
        int f = i % 9;
        float3 root = i % 4 == 3 ? mix(oranges[f].xyz + float3(0, oranges[f].w, 0), hung[f], 0.15 + 0.6 * b) : i % 6 == 5 ? mix(boughs[i % 12 == 5 ? 1 : 4], boughs[i % 12 == 5 ? 6 : 7], b) : mix(boughs[k], boughs[k + 1], along - k);
        float size = 0.62 + 0.42 * b;
        float3 q = p - root;
        if (length(q) > size + 0.35) { best.d = min(best.d, SKIP(max(length(q) - size - 0.10, 0.05))); continue; }
        q = q * aim(c * 6.28, 0.55 - 1.5 * e, (b - 0.5) * 1.9);
        float d = leafAt(q, size, size * 0.27, 0.20 + 0.16 * a, shade);
        if (d < best.d) best = { d, 4, float3(q.x / size, q.y, q.z / (size * 0.27)), float(i) };
    }
    return best;
}

static float3 citrus(float2 uv, thread float &solid) {
    float3 ro = float3(0.05, 0.10, -5.2), sun = normalize(float3(-0.52, 0.72, -0.36)), rd = normalize(float3(uv.x, uv.y + 0.01, 1.42));
    // The rest of the grove, far out of focus.
    float3 back = mix(float3(0.10, 0.27, 0.035), float3(0.55, 0.70, 0.20), smoothstep(-0.45, 0.55, uv.y + 0.35 * uv.x * -1 + 0.35 * (fbm(uv * 2.2 + 4, 3) - 0.5)));
    back = mix(back, float3(0.45, 0.76, 1.00), smoothstep(0.30, 0.75, uv.y - 0.25 * uv.x + 0.5 * (vn(uv * 2.4 + 9) - 0.5)) * 0.75);
    for (int i = 0; i < 54; i++) {
        float2 r = h22(float2(i, i * 1.7 + 3)), c = (r * 2 - 1) * float2(1.12, 0.72);
        float size = mix(0.045, 0.135, h11(i * 3.3)), d = length(uv - c), disc = smoothstep(size, size * 0.94, d) * (0.72 + 0.45 * smoothstep(size * 0.55, size, d));
        float pick = h11(i * 9.1);
        float3 light = pick < 0.40 ? float3(1.30, 0.42, 0.04) : pick < 0.72 ? float3(0.50, 0.80, 0.16) : float3(1.25, 1.20, 0.80);
        back = mix(back, light, disc * mix(0.10, 0.42, h11(i * 5.7)));
    }
    solid = 0;
    float t = 2.5;
    Fruit hit = { 1e3, 0, 0, 0 };
    for (int i = 0; i < 130 && t < 9; i++) { hit = grove(ro + rd * t); if (hit.d < 0.0012) break; t += hit.d * 0.85; }
    if (hit.d > 0.004) return back;
    solid = 1;
    float3 p = ro + rd * t;
    float2 k = float2(1, -1) * 0.0022;
    float3 n = normalize(k.xyy * grove(p + k.xyy).d + k.yyx * grove(p + k.yyx).d + k.yxy * grove(p + k.yxy).d + k.xxx * grove(p + k.xxx).d);
    float light = 1, open = 1;
    for (float s = 0.03; s < 3.5; s *= 1.40) light = min(light, saturate(0.02 + 11 * grove(p + sun * s, true).d / s));
    for (int i = 1; i < 5; i++) open -= max(0.0, 0.11 * i - grove(p + n * 0.11 * i, true).d) * 0.75 / i;
    open = saturate(open);
    float3 color, extra = 0;
    float shine = 0, rough_ = 40, facing = saturate(dot(n, sun)), dif = facing;
    if (hit.what == 1) {
        float3 m = normalize(hit.local);
        float ripe = saturate(0.62 + 0.5 * vn3(m * 1.6 + hit.id * 3) - 0.30 * smoothstep(0.72, 1.0, m.y)), pores = vn3(m * 58);
        color = mix(float3(0.78, 0.250, 0.010), float3(0.80, 0.140, 0.004), ripe) * (0.90 + 0.16 * pores);
        n = normalize(n + 0.13 * (float3(vn3(m * 58 + 3), pores, vn3(m * 58 + 9)) - 0.5));
        shine = 0.55; rough_ = 34;
        // Light that has been inside the peel.
        extra = float3(1.0, 0.30, 0.02) * pow(1 - saturate(dot(n, -rd)), 2.0) * 0.30;
    } else if (hit.what == 4) {
        float rib = smoothstep(0.09, 0.02, abs(hit.local.z)), veins = smoothstep(0.80, 0.99, cos((hit.local.x * 1.0 - abs(hit.local.z) * 0.11) * 76));
        color = mix(float3(0.030, 0.125, 0.014), float3(0.095, 0.230, 0.030), h11(hit.id * 4.7)) * (0.85 + 0.3 * vn3(p * 13));
        color = mix(color, color * 1.9 + float3(0.02, 0.03, 0), max(rib, veins * 0.30));
        n = normalize(n + 0.10 * veins * float3(0.4, 0, 0.3));
        shine = 0.42; rough_ = 46;
        // Seen against the sun, a leaf glows.
        float through = saturate(-dot(n, sun)) * light;
        extra = float3(0.42, 0.80, 0.06) * (through * 1.35 + 0.05);
    } else if (hit.what == 3) color = float3(0.11, 0.19, 0.035);
    else color = mix(float3(0.16, 0.105, 0.060), float3(0.30, 0.215, 0.135), vn3(p * float3(9, 26, 26)));
    float3 sky = mix(float3(0.42, 0.52, 0.22), float3(0.62, 0.86, 1.10), saturate(0.5 + 0.5 * n.y));
    float3 lit = color * (float3(4.1, 3.45, 2.35) * dif * light + sky * open * 0.95) + extra * open;
    float3 h = normalize(sun - rd);
    lit += shine * pow(saturate(dot(n, h)), rough_) * light * float3(3.0, 2.8, 2.3);
    float f = pow(1 - saturate(dot(n, -rd)), 5.0);
    lit += shine * (0.05 + 0.6 * f) * sky * open;
    return mix(lit, back, smoothstep(5.6, 8.2, t) * 0.55);
}

// ---------------------------------------------------------------- Windowlight

struct Thing { float d; int what; float3 local; float id; };

static float vessel(float3 p, float low, float high, float h, float round_) {
    float2 q = float2(length(p.xz), p.y - h * 0.5);
    float r = mix(low, high, saturate(p.y / h));
    float2 d = abs(float2(q.x, q.y)) - float2(r, h * 0.5) + round_;
    float solid = (min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - round_) * 0.92;
    return max(solid, -(max(q.x - r + 0.035, h * 0.5 - 0.10 - q.y) * 0.92));
}

static float slab(float3 p, float3 b, float r) { float3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }

constant float tableTop = -1.12;

static Thing room(float3 p, bool shade = false) {
    Thing best = { 1.35 - p.z, 1, p, 0 };
    { float d = slab(p - float3(0, tableTop - 0.09, -0.35), float3(6, 0.09, 1.45), 0.025); if (d < best.d) best = { d, 2, p, 0 }; }
    // On the right, a rubber plant in a clay pot.
    float3 a = p - float3(2.25, tableTop, 0.15);
    { float d = vessel(a, 0.27, 0.37, 0.62, 0.03); if (d < best.d) best = { d, 3, a, 0 }; d = max(length(a.xz) - 0.33, abs(a.y - 0.50) - 0.02); if (d < best.d) best = { d, 4, a, 0 }; }
    float3 stem0 = float3(0, 0.5, 0), stem1 = float3(0.05, 1.25, -0.04), stem2 = float3(-0.06, 2.15, 0.02);
    { float d = min(capsule(a, stem0, stem1, 0.034, 0.027), capsule(a, stem1, stem2, 0.027, 0.014)); if (d < best.d) best = { d, 5, a, 0 }; }
    if (length(a - float3(0, 1.55, 0)) < 1.75) for (int i = 0; i < 19; i++) {
        float f = (i + 0.5) / 19, r = h11(i * 3.1 + 0.7);
        float3 root = f < 0.5 ? mix(stem0 + float3(0, 0.22, 0), stem1, f * 2) : mix(stem1, stem2, f * 2 - 1), q = a - root;
        float size = mix(0.86, 0.46, f) * (0.85 + 0.3 * r);
        if (length(q) > size + 0.25) { best.d = min(best.d, SKIP(max(length(q) - size - 0.05, 0.05))); continue; }
        q = q * aim(i * 2.4 + r * 0.5, mix(0.25, 1.05, f) - 0.25 * r, (r - 0.5) * 0.8);
        float stalk = capsule(q, float3(0), float3(0.16, 0, 0), 0.012, 0.010), d = min(stalk, leafAt(q - float3(0.13, 0, 0), size, size * 0.30, 0.22 + 0.12 * r, shade));
        if (d < best.d) best = { d, 6, float3((q.x - 0.13) / size, q.y, q.z / (size * 0.30)), float(i) };
    } else best.d = min(best.d, SKIP(length(a - float3(0, 1.55, 0)) - 1.6));
    // On the left, a tall vase with a few olive stems.
    float3 b = p - float3(-2.42, tableTop, 0.05);
    {
        float y = saturate(b.y / 0.95), r = 0.115 + 0.165 * sin(3.14159 * pow(y, 0.72)) * (1 - 0.35 * y) + 0.02 * smoothstep(0.92, 1.0, y);
        float d = max(length(b.xz) - r, abs(b.y - 0.475) - 0.475) * 0.8;
        if (d < best.d) best = { d, 7, b, 0 };
    }
    if (length(b - float3(0.1, 1.75, 0)) < 1.5) for (int s = 0; s < 4; s++) {
        float r = h11(s * 4.3 + 1), lean = (s - 1.5) * 0.34;
        float3 tip = float3(lean + 0.10, 1.95 + 0.42 * r, -0.28 + 0.24 * s * 0.6), foot = float3(lean * 0.10, 0.85, 0);
        float h = saturate(dot(b - foot, tip - foot) / dot(tip - foot, tip - foot));
        float d = length(b - mix(foot, tip, h) - float3(0.10 * sin(h * 3.0) * sign(lean), 0, 0)) - mix(0.012, 0.005, h);
        if (d < best.d) best = { d, 5, b, 1 };
        for (int i = 0; i < 13; i++) {
            float f = 0.22 + 0.78 * i / 12.0, k = h11(s * 17 + i * 3.7);
            float3 q = b - mix(foot, tip, f) - float3(0.10 * sin(f * 3.0) * sign(lean), 0, 0);
            if (length(q) > 0.42) { best.d = min(best.d, SKIP(max(length(q) - 0.34, 0.04))); continue; }
            q = q * aim(i * 2.4 + s, 0.75 - 0.5 * k, k * 3);
            float leaf = leafAt(q, 0.23 + 0.09 * k, 0.040, 0.03, shade);
            if (leaf < best.d) best = { leaf, 8, q, float(i) };
        }
    } else best.d = min(best.d, SKIP(length(b - float3(0.1, 1.75, 0)) - 1.35));
    // Between them: books, and a cup on top.
    float3 c = p - float3(-1.30, tableTop, -0.45);
    for (int i = 0; i < 3; i++) {
        float3 q = c - float3(0.02 * i, 0.065 + 0.125 * i, 0);
        q.xz = turn(0.22 - 0.17 * i) * q.xz;
        float d = slab(q, float3(0.46 - 0.03 * i, 0.058, 0.32 - 0.02 * i), 0.012);
        if (d < best.d) best = { d, 9, q, float(i) };
    }
    float3 cup = c - float3(0.05, 0.378, 0);
    { float d = vessel(cup, 0.095, 0.130, 0.185, 0.02); float2 ring = float2(length(cup.xy - float2(0.155, 0.095)) - 0.058, cup.z); d = min(d, length(ring) - 0.014); if (d < best.d) best = { d, 10, cup, 0 }; }
    return best;
}

/// The sun comes through a window we don't see, past a branch that we don't see either.
static float pane(float3 p, float3 sun) {
    float2 q = (p + sun * ((-7.0 - p.z) / sun.z)).xy - float2(-4.05, 5.10);
    float2 cell = abs(fract(q / float2(1.32, 1.42)) - 0.5) * float2(1.32, 1.42), id = floor(q / float2(1.32, 1.42));
    float soft = 0.035, open = smoothstep(0.60 + soft, 0.60 - soft, cell.x) * smoothstep(0.65 + soft, 0.65 - soft, cell.y);
    open *= step(-2.0, id.x) * step(id.x, 1.0) * step(-2.0, id.y) * step(id.y, 1.0);
    float shade = 0;
    for (int i = 0; i < 34; i++) {
        float f = i / 33.0, k = h11(i * 2.3 + 0.4);
        float2 along = mix(float2(2.9, 2.5), float2(-1.7, 0.1), f) + float2(0, 0.55 * sin(f * 5.0)), z = q - along;
        z = turn((i % 2 == 0 ? 1.0 : -1.1) + 0.6 * k + 0.5) * z;
        float l = 0.52 + 0.30 * k, x = z.x / l, w = 0.150 * sin(3.14159 * saturate(x));
        shade = max(shade, smoothstep(0.05, -0.03, abs(z.y) - w) * step(0.0, x) * step(x, 1.0));
    }
    return open * (1 - 0.86 * shade);
}

static float3 windowlight(float2 uv, thread float &solid) {
    solid = 0;
    float3 ro = float3(0, 0.42, -5.6), sun = normalize(float3(-0.52, 0.60, -0.72)), rd = normalize(float3(uv.x, uv.y - 0.045, 1.50));
    float t = 2.5;
    Thing hit = { 1e3, 0, 0, 0 };
    for (int i = 0; i < 150 && t < 12; i++) { hit = room(ro + rd * t); if (hit.d < 0.0010) break; t += hit.d * 0.88; }
    float3 p = ro + rd * t;
    float2 k = float2(1, -1) * 0.0022;
    float3 n = normalize(k.xyy * room(p + k.xyy).d + k.yyx * room(p + k.yyx).d + k.yxy * room(p + k.yxy).d + k.xxx * room(p + k.xxx).d);
    float light = pane(p, sun), open = 1;
    for (float s = 0.03; s < 5; s *= 1.36) light = min(light, saturate(0.0 + 12 * room(p + sun * s, true).d / s) * (light > 0 ? 1.0 : 0.0) + 0.0);
    for (int i = 1; i < 6; i++) open -= max(0.0, 0.13 * i - room(p + n * 0.13 * i, true).d) * 0.62 / i;
    open = saturate(open);
    float3 color, extra = 0;
    float shine = 0, rough_ = 40;
    if (hit.what == 1) {
        float trowel = fbm(p.xy * float2(2.2, 3.1) + 0.9 * fbm(p.xy * 1.3, 3), 6);
        color = float3(0.80, 0.70, 0.585) * (0.90 + 0.18 * trowel);
        float e = 0.012, m = fbm(p.xy * float2(2.2, 3.1), 6);
        n = normalize(n + 0.55 * float3(m - fbm((p.xy + float2(e, 0)) * float2(2.2, 3.1), 6), m - fbm((p.xy + float2(0, e)) * float2(2.2, 3.1), 6), 0) * 2);
    } else if (hit.what == 2) {
        float2 g = float2(p.x * 0.55, p.z * 5.5 + 0.9 * vn(float2(p.x * 0.5, 3)) + 0.3 * vn(float2(p.x * 1.7, p.z * 2)));
        float grain = fbm(float2(g.x * 2.5, g.y * 5), 4), line = smoothstep(0.52, 0.72, vn(float2(g.x * 2, g.y * 13)));
        float board = floor(p.z / 0.72 + 0.35), gap = smoothstep(0.012, 0.003, abs(fract(p.z / 0.72 + 0.35) - 0.5) < 0.485 ? 1.0 : 0.0);
        color = mix(float3(0.40, 0.225, 0.105), float3(0.60, 0.375, 0.195), grain) * (0.88 + 0.20 * h11(board + 3)) * (1 - 0.35 * line) * (1 - 0.6 * (1 - gap) * 0);
        shine = 0.16; rough_ = 26;
    } else if (hit.what == 3) { color = float3(0.62, 0.265, 0.135) * (0.82 + 0.30 * fbm(float2(atan2(hit.local.z, hit.local.x) * 3, hit.local.y * 9), 4)); if (hit.local.y > 0.50) color *= 1.12; }
    else if (hit.what == 4) color = float3(0.10, 0.065, 0.042) * (0.6 + 0.9 * vn(p.xz * 40));
    else if (hit.what == 5) color = float3(0.24, 0.185, 0.095);
    else if (hit.what == 6) {
        float rib = smoothstep(0.10, 0.02, abs(hit.local.z)), veins = smoothstep(0.86, 1.0, cos((hit.local.x - abs(hit.local.z) * 0.10) * 92));
        color = mix(float3(0.022, 0.110, 0.030), float3(0.060, 0.180, 0.045), h11(hit.id * 3.7));
        color = mix(color, float3(0.24, 0.36, 0.12), max(rib * 0.8, veins * 0.20));
        shine = 0.55; rough_ = 38;
        extra = float3(0.36, 0.62, 0.08) * saturate(-dot(n, sun)) * light * 1.1;
    } else if (hit.what == 7) { color = float3(0.86, 0.83, 0.77) * (0.92 + 0.10 * vn(float2(atan2(hit.local.z, hit.local.x) * 4, hit.local.y * 26))); shine = 0.22; rough_ = 50; }
    else if (hit.what == 8) { color = mix(float3(0.140, 0.190, 0.095), float3(0.290, 0.345, 0.205), h11(hit.id * 2.1)); extra = float3(0.40, 0.50, 0.16) * saturate(-dot(n, sun)) * light * 0.7; shine = 0.12; }
    else if (hit.what == 9) {
        float3 covers[3] = { float3(0.20, 0.33, 0.36), float3(0.78, 0.52, 0.22), float3(0.66, 0.27, 0.19) };
        bool pages = abs(hit.local.y) < 0.045 && (hit.local.z < -0.28 + 0.02 * hit.id || hit.local.x > 0.43 - 0.03 * hit.id);
        color = pages ? float3(0.88, 0.82, 0.70) * (0.80 + 0.22 * sin(hit.local.y * 900)) : covers[int(hit.id)];
    } else { color = float3(0.92, 0.89, 0.83); shine = 0.42; rough_ = 70; }
    // Sun, the glow of the whole bright room, and what the sunlit wall and table give back.
    float dif = saturate(dot(n, sun));
    float3 lit = color * (float3(4.6, 3.55, 2.20) * dif * light + float3(0.58, 0.62, 0.70) * (0.62 + 0.38 * n.y) * open + float3(0.62, 0.42, 0.24) * open * (0.42 + 0.30 * saturate(-n.y) + 0.22 * saturate(n.z)));
    lit += extra;
    float3 h = normalize(sun - rd);
    lit += shine * pow(saturate(dot(n, h)), rough_) * light * float3(3.2, 2.7, 2.0) + shine * (0.04 + 0.5 * pow(1 - saturate(dot(n, -rd)), 5.0)) * float3(0.75, 0.72, 0.70) * open;
    // Dust in the beam.
    float beam = 0, jitter = h21(uv * 771.3);
    for (int i = 0; i < 22; i++) beam += pane(ro + rd * t * (0.35 + 0.65 * (i + jitter) / 22), sun);
    return lit * 0.92 + float3(1.0, 0.80, 0.50) * beam / 22 * 0.10;
}
