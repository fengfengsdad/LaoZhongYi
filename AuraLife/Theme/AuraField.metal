// AuraField.metal
// 气韵场：通透黑玻璃球（清透抛光 ↔ 发沉磨砂）+ 全屏无边界柔烟 + 冷暖明暗深色天幕。
// 规范见 docs/01-aura-orb.md §3。
//
// 维度分工：
//   thermal  (-1...1) → 色相与天幕冷暖：霜蓝/深霜夜蓝 ← 月白珍珠/暗岩月光雾 → 琥珀金/深暖赭
//   clarity  ( 0...1) → 抛光玻璃↔磨砂起雾、烟的上飘↔下坠与浓淡饱和度、天幕清亮↔沉暗
//   vitality ( 0...1) → 内光明度、球体大小、呼吸幅度、烟雾舒展范围、天幕空气光感

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// MARK: - Noise

static float sq(float x) { return x * x; }

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float vnoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

static float fbm(float2 p) {
    float v = 0.0;
    float a = 0.5;
    const float2x2 m = float2x2(float2(1.6, 1.2), float2(-1.2, 1.6));
    for (int i = 0; i < 4; i++) {
        v += a * vnoise(p);
        p = m * p;
        a *= 0.5;
    }
    return v;
}

// MARK: - Color & Atmosphere Palette (路线 A：深色天幕随冷暖与明暗呼吸)

/// neutralStyle: 0 月白珍珠（正式默认）| 1 淡青玉 | 2 晨曦香槟 | 3 汝窑天青 | 4 暮山烟紫
static float3 neutralSmokeHue(float style) {
    int s = int(round(style));
    if (s == 1) return float3(0.425, 0.620, 0.575); // 淡青玉
    if (s == 2) return float3(0.865, 0.815, 0.705); // 晨曦香槟
    if (s == 3) return float3(0.585, 0.710, 0.700); // 汝窑天青
    if (s == 4) return float3(0.715, 0.675, 0.775); // 暮山烟紫
    return float3(0.910, 0.890, 0.840);             // 月白珍珠 #E8E3D6（正式默认）
}

static float3 neutralSkyBase(float style) {
    int s = int(round(style));
    if (s == 1) return float3(0.068, 0.112, 0.108); // 柔青玉底
    if (s == 2) return float3(0.105, 0.096, 0.080); // 深暖石
    if (s == 3) return float3(0.072, 0.105, 0.112); // 深青灰瓦
    if (s == 4) return float3(0.088, 0.082, 0.115); // 深暮紫墨
    return float3(0.095, 0.092, 0.088);             // 暗岩灰（正式默认）
}

static float3 neutralSkyGlow(float style) {
    int s = int(round(style));
    if (s == 1) return float3(0.205, 0.315, 0.295); // 青玉天光
    if (s == 2) return float3(0.330, 0.295, 0.235); // 柔和晨光晕
    if (s == 3) return float3(0.215, 0.298, 0.310); // 雨后天青雾
    if (s == 4) return float3(0.265, 0.245, 0.345); // 柔和岚紫光
    return float3(0.315, 0.305, 0.282);             // 柔亮月光雾（正式默认）
}

static float3 smokeHue(float thermal, float neutralStyle) {
    const float3 cold  = float3(0.520, 0.720, 0.900); // 清冽霜蓝 #85B8E6
    float3 mid         = neutralSmokeHue(neutralStyle);
    float3 amber       = int(round(neutralStyle)) == 2
                       ? float3(0.910, 0.580, 0.265)
                       : float3(0.875, 0.651, 0.353); // 琥珀金 #DFA65A
    float t = clamp(thermal, -1.0, 1.0);
    return t < 0.0 ? mix(mid, cold, -t) : mix(mid, amber, t);
}

static float3 smokeColor(float thermal, float heavy, float neutralStyle) {
    float3 c = smokeHue(thermal, neutralStyle);
    // 发沉：只降饱和、略压暗，不改色相
    float grey = dot(c, float3(0.299, 0.587, 0.114));
    c = mix(c, float3(grey), heavy * 0.50);
    return c * mix(1.04, 0.78, heavy);
}

/// 深色天幕：偏寒是清冽深霜蓝、平和默认是暗岩月光雾、偏热是温润暗琥珀；发沉/蓄能自然收暗。
static float3 skyAtmosphere(float2 position, float2 size, float2 orbCenter,
                            float thermal, float clarity, float vitality,
                            float settle, float neutralStyle) {
    float t = clamp(thermal, -1.0, 1.0);

    const float3 coldBase  = float3(0.045, 0.095, 0.185); // 清冽深霜夜蓝
    float3 midBase         = neutralSkyBase(neutralStyle);
    const float3 amberBase = float3(0.088, 0.052, 0.030); // 温润深暖赭

    const float3 coldGlow  = float3(0.155, 0.300, 0.485);
    float3 midGlow         = neutralSkyGlow(neutralStyle);
    const float3 amberGlow = float3(0.285, 0.170, 0.075);

    float3 baseCol = t < 0.0 ? mix(midBase, coldBase, -t) : mix(midBase, amberBase, t);
    float3 glowCol = t < 0.0 ? mix(midGlow, coldGlow, -t) : mix(midGlow, amberGlow, t);

    float2 uv = position / max(size, float2(1.0));
    float2 orbUV = orbCenter / max(size, float2(1.0));

    // 饱满 + 清透时天幕透出清亮空气光；发沉/蓄能时收暗沉静，但保留冷暖色底
    float airLight = mix(0.36, 1.0, vitality) * mix(0.48, 1.0, clarity);

    // 围绕球体并微偏上方的宽广天光（绝无硬边）
    float2 d = (uv - float2(orbUV.x, orbUV.y - 0.05)) * float2(1.0, size.y / max(size.x, 1.0));
    float radialGlow = exp(-dot(d, d) * 2.1) * (1.0 - 0.42 * settle);

    // 顶部微弱天穹渐变，让整屏有空间纵深
    float zenith = exp(-uv.y * 1.9) * 0.48;

    return baseCol * mix(0.84, 1.24, airLight) + glowCol * (radialGlow * 0.96 + zenith * 0.60) * airLight;
}

// MARK: - Unified Organic Smoke (所有状态统一柔和无边界真烟)

/// q: 以球心为原点、以球半径为单位的坐标；screen: 屏幕坐标（pt）。
static float smokeField(float2 q, float2 screen, float2 size, float time,
                        float clarity, float vitality, float settle) {
    float heavy = 1.0 - clarity;

    // 统一双层域扭曲柔烟：清透轻快上飘，发沉缓慢下坠
    float flowRate = mix(0.14, 0.34, clarity);
    float riseDir = mix(-0.85, 1.0, clarity); // 负=下坠，正=上飘
    float driftY = riseDir * flowRate * time;

    float2 p = q * mix(0.76, 0.92, clarity) + float2(sin(time * 0.055) * 0.28, driftY);

    // 两次域扭曲产生自然卷曲的柔烟团，绝无尖锐折线
    float2 w1 = float2(
        fbm(p + float2(0.0, driftY * 0.45)),
        fbm(p + float2(4.3, 1.9) - float2(0.0, driftY * 0.30))
    );
    float2 w2 = float2(
        fbm(p * 1.12 + (w1 - 0.5) * 1.85 + float2(1.7, 8.4)),
        fbm(p * 1.12 + (w1 - 0.5) * 1.85 + float2(7.6, 2.5))
    );

    float cloud = fbm(p * 1.05 + (w2 - 0.5) * 2.05);
    float fine = fbm(p * 2.15 + (w2 - 0.5) * 2.35 + float2(0.0, driftY * 0.25));

    // 柔和烟雾主体 + 细腻烟缕层次（始终是柔烟，不再切硬纹）
    float tex = smoothstep(0.24, 0.84, cloud) * 0.72
              + smoothstep(0.36, 0.88, fine) * mix(0.28, 0.42, clarity);

    // 用低频噪声揉散空间遮罩坐标，彻底消除任何圆形/椭圆边界感
    float2 qm = q + (w1 - 0.5) * 1.15;

    // 1. 球周柔雾包络（饱满舒展更远，蓄能贴近球身）
    float reach = mix(1.32, 2.28, vitality);
    float aura = exp(-dot(qm, qm) / (reach * reach));

    // 2. 清透时：自然向上飘散的宽广柔烟（无硬切边）
    float2 upShift = qm - float2(0.0, -0.85);
    float plume = exp(-sq(upShift.x / (1.05 + max(-qm.y, 0.0) * 0.45)))
                * exp(-sq(upShift.y / 1.65))
                * smoothstep(1.1, -0.35, qm.y);

    // 3. 发沉时：缓慢下沉、在球体下方铺开的浓雾
    float2 lowShift = qm - float2(0.0, 1.25);
    float pool = exp(-sq(lowShift.x / (1.85 + 0.9 * vitality)))
               * exp(-sq(lowShift.y / (0.85 + 0.35 * heavy)));

    float orbMask = aura * mix(0.68, 0.82, vitality)
                  + plume * clarity * (0.72 + 0.35 * vitality)
                  + pool * heavy * 1.18;

    // 上滑牵引：球离开过程中在下方拉出柔和烟尾
    float down = max(qm.y, 0.0);
    float trail = exp(-sq(qm.x / 1.05))
                * exp(-down / (1.1 + settle * 4.5))
                * smoothstep(-0.4, 0.5, qm.y)
                * saturate(settle * (1.0 - settle) * 4.0);

    // 屏幕两侧氛围烟：用噪声揉散内缘，避免变成两条竖直边带
    float ux = screen.x / max(size.x, 1.0);
    float uy = screen.y / max(size.y, 1.0);
    float edgeNoise = (w1.x - 0.5) * 0.22;
    float leftEdge = smoothstep(0.46 + edgeNoise, -0.05, ux);
    float rightEdge = smoothstep(0.54 + edgeNoise, 1.05, ux);
    float edge = max(leftEdge, rightEdge);
    float sideFlow = 0.65 + 0.35 * sin(uy * 4.2 - driftY * 1.4);
    float side = pow(edge, 1.45) * sideFlow * (0.16 + 0.72 * settle) * (0.55 + 0.45 * vitality);

    float mask = orbMask * (1.0 - 0.82 * settle) + trail * 0.62 + side;
    return saturate(tex * mask * mix(0.92, 1.28, heavy));
}

// MARK: - Main

[[ stitchable ]] half4 auraField(float2 position, half4 color,
                                 float2 size, float time,
                                 float thermal, float clarity, float vitality,
                                 float2 orbCenter, float orbRadius,
                                 float settle, float tapAge,
                                 float neutralStyle) {
    float heavy = 1.0 - clarity;
    float3 col = smokeColor(thermal, heavy, neutralStyle);
    float3 pureHue = smokeHue(thermal, neutralStyle);
    float brightness = mix(0.62, 1.12, vitality) * mix(1.0, 0.78, heavy);

    // 呼吸：蓄能慢而浅，饱满深而有生命力
    float period = 7.4 - vitality * 3.0;
    float breath = sin(time * 6.2831853 / period);
    float R = orbRadius * (0.88 + 0.12 * vitality) * (1.0 + breath * (0.012 + 0.026 * vitality));

    // 重心：发沉微沉，清透轻浮
    float2 c = orbCenter + float2(0.0, heavy * orbRadius * 0.12
                                       + sin(time * 0.65) * orbRadius * (0.012 + 0.022 * clarity));
    float2 q = (position - c) / max(R, 1.0);
    float r = length(q);

    // ── 背景深色天幕 + 气韵柔烟 ──
    float3 bg = skyAtmosphere(position, size, c, thermal, clarity, vitality, settle, neutralStyle);
    // 球后极柔环境遮蔽，稳住立体感
    bg *= 1.0 - 0.24 * exp(-max(r - 0.96, 0.0) * 5.0) * (1.0 - settle);

    float dens = smokeField(q, position, size, time, clarity, vitality, settle);
    float3 outside = bg + col * dens * 0.88 * brightness;

    // 轻点微涟漪
    if (tapAge < 1.25) {
        float k = tapAge / 1.25;
        float ringR = 1.0 + (1.0 - sq(1.0 - k)) * 0.72;
        float ring = exp(-sq((r - ringR) * R / 2.8)) * (1.0 - k) * 0.26;
        outside += pureHue * ring;
    }

    // ── 光学黑水晶球（清透 = 抛光通透玻璃，发沉 = 蒙雾磨砂玻璃）──
    float aa = 1.4 / max(R, 1.0);
    float inside = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);

    float3 result = outside;
    if (inside > 0.0) {
        float rr = min(r, 1.0);
        float z = sqrt(max(0.0, 1.0 - rr * rr));
        float3 N = normalize(float3(q.x, q.y, z));
        float3 V = float3(0.0, 0.0, 1.0);
        float3 L = normalize(float3(-0.52, -0.60, 0.60));
        float3 H = normalize(L + V);

        // 1. 球面透镜折射（清透时清晰折射背景天幕与烟雾，带极微弱色散；发沉时折射减弱）
        float refractStrength = mix(0.28, 0.68, clarity);
        float lensBend = 0.42 + 0.58 * (1.0 - z);
        float2 qr = q * (1.0 - lensBend * refractStrength);
        float2 screenR = c + qr * R;

        float3 seenBg = skyAtmosphere(screenR, size, c, thermal, clarity, vitality, settle, neutralStyle);
        float densC = smokeField(qr, screenR, size, time, clarity, vitality, settle);

        // 边缘极微弱色散（清透玻璃专属，绝非彩虹滤镜）
        float dispAmt = 0.032 * clarity * sq(rr);
        float densWarm = smokeField(qr * (1.0 - dispAmt), screenR, size, time, clarity, vitality, settle);
        float densCool = smokeField(qr * (1.0 + dispAmt), screenR, size, time, clarity, vitality, settle);
        float3 refractedSmoke = float3(
            col.r * mix(densC, densWarm, 0.55),
            col.g * densC,
            col.b * mix(densC, densCool, 0.55)
        );
        float transmission = mix(0.24, 0.76, clarity);
        float3 seen = (seenBg * 0.85 + refractedSmoke * 1.05 * brightness) * transmission;

        // 2. 深色玻璃本体吸收（比尔-朗伯厚薄感：中心通透、边缘略深）
        float3 glassTint = mix(float3(0.015, 0.020, 0.022), pureHue * 0.06, 0.45);
        float3 body = glassTint * mix(1.0, 0.55, smoothstep(0.55, 1.0, rr));

        // 3. 内部气韵光核（饱满透亮生动，蓄能轻柔内敛）
        float coreRadius = 0.16 + 0.26 * vitality;
        float core = exp(-dot(q - float2(0.0, 0.04), q - float2(0.0, 0.04)) / coreRadius);
        float3 coreCol = pureHue * (0.14 + 0.62 * vitality) * mix(1.0, 0.48, heavy) * core;

        // 4. 底部内部焦散亮弧（清透玻璃核心特征：光穿过球体在右下内壁聚出通透亮弧）
        float2 oppDir = normalize(float2(0.52, 0.60));
        float align = saturate(dot(normalize(q + float2(1e-5)), oppDir));
        float arcRadial = exp(-sq((rr - 0.74) / 0.15));
        float caustic = pow(align, 3.2) * arcRadial * clarity * (0.35 + 0.65 * vitality);
        float3 causticCol = mix(pureHue, float3(0.92, 0.97, 1.0), 0.35) * caustic * 0.52;

        // 5. 发沉时球内起雾 → 自然过渡为磨砂玻璃质感
        float fogN = 0.5 + 0.5 * fbm(q * 2.4 + float2(0.0, -time * 0.06));
        float fog = heavy * (0.35 + 0.65 * smoothstep(-0.45, 0.85, q.y)) * fogN;
        float3 fogCol = mix(col, float3(0.45, 0.50, 0.54), 0.52) * 0.42 * fog;

        // 6. 方向性弱菲涅尔折射边（随光线方向明暗变化，无死板白圈）
        float fres = pow(1.0 - z, 3.4);
        float lightFace = 0.28 + 0.72 * saturate(dot(N.xy, L.xy) * 0.75 + 0.35);
        float backBounce = 0.25 + 0.75 * saturate(dot(N.xy, -L.xy));
        float3 rim = pureHue * fres * (0.28 * lightFace + 0.20 * backBounce) * mix(0.45, 1.0, clarity)
                   + float3(0.88, 0.94, 1.0) * fres * 0.09 * lightFace * clarity;

        // 7. 曲面窗光高光：清透时轮廓利落、光泽通透（玻璃感）；发沉时散开变柔（磨砂感）
        float ndh = max(dot(N, H), 0.0);
        float crispSpec = pow(ndh, mix(14.0, 96.0, clarity)) * mix(0.09, 0.42, clarity);
        // 极柔曲面窗光月牙（清透玻璃的抛光倒影）
        float windowReflection = smoothstep(0.955, 0.988, ndh) * clarity * 0.20;
        // 次级微弱环境反光
        float softSheen = pow(ndh, 10.0) * mix(0.08, 0.05, clarity);
        float3 specCol = mix(float3(0.94, 0.98, 1.0), pureHue, 0.16)
                       * (crispSpec + windowReflection + softSheen);

        float3 orb = body + seen + coreCol + causticCol + fogCol + rim + specCol;
        result = mix(outside, orb, inside);
    }

    // 轻微抖动，避免深色天幕出现色带
    result += (hash21(position + fract(time)) - 0.5) / 255.0;
    return half4(half3(saturate(result)), 1.0h);
}
