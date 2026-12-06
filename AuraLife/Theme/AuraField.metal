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

/// 浅白宣纸天幕（预览用）：宣纸米白底色，随寒热微调冷暖。
static float3 lightSkyAtmosphere(float2 position, float2 size, float2 orbCenter,
                                 float thermal, float clarity, float vitality, float settle) {
    float t = clamp(thermal, -1.0, 1.0);
    const float3 coldPaper  = float3(0.925, 0.949, 0.975); // 冷雾霜白
    const float3 pearlPaper = float3(0.976, 0.965, 0.945); // 温润宣纸白 #F9F6F1
    const float3 warmPaper  = float3(0.985, 0.952, 0.910); // 暖阳米白

    float3 paper = t < 0.0 ? mix(pearlPaper, coldPaper, -t) : mix(pearlPaper, warmPaper, t);
    // 发沉或蓄能时，纸面略微沉静一分
    paper *= mix(0.94, 1.0, mix(0.45, 1.0, clarity) * mix(0.75, 1.0, vitality));

    float2 uv = position / max(size, float2(1.0));
    float2 orbUV = orbCenter / max(size, float2(1.0));
    float2 d = (uv - orbUV) * float2(1.0, size.y / max(size.x, 1.0));
    float centerLift = exp(-dot(d, d) * 2.2) * (1.0 - 0.5 * settle) * 0.025 * vitality;
    return saturate(paper + centerLift);
}

/// 浅白底上的矿石水墨烟色（用半透明着色代替发光，确保白底上清晰高级）。
static float3 lightInkSmokeColor(float thermal, float heavy, float neutralStyle) {
    int s = int(round(neutralStyle));
    float3 midInk = float3(0.42, 0.44, 0.45); // 默认月白珍珠 → 温润淡烟墨灰
    if (s == 1) midInk = float3(0.28, 0.46, 0.43); // 淡青玉墨
    if (s == 2) midInk = float3(0.56, 0.49, 0.36); // 浅香槟茶墨
    if (s == 3) midInk = float3(0.36, 0.48, 0.49); // 汝窑天青墨
    if (s == 4) midInk = float3(0.46, 0.42, 0.54); // 暮山紫墨

    const float3 coldInk = float3(0.28, 0.46, 0.65); // 霜蓝墨
    const float3 warmInk = float3(0.70, 0.44, 0.19); // 琥珀赭墨
    float t = clamp(thermal, -1.0, 1.0);
    float3 c = t < 0.0 ? mix(midInk, coldInk, -t) : mix(midInk, warmInk, t);
    float grey = dot(c, float3(0.299, 0.587, 0.114));
    return mix(c, float3(grey * 0.78), heavy * 0.52);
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
                                 float neutralStyle, float lightBackdrop) {
    float heavy = 1.0 - clarity;
    float isLight = clamp(lightBackdrop, 0.0, 1.0);
    float3 col = smokeColor(thermal, heavy, neutralStyle);
    float3 pureHue = smokeHue(thermal, neutralStyle);
    float3 inkCol = lightInkSmokeColor(thermal, heavy, neutralStyle);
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

    float dens = smokeField(q, position, size, time, clarity, vitality, settle);

    // ── 背景天幕 + 气韵柔烟（深色天幕发光叠加 vs 浅白宣纸水墨着色）──
    float3 darkBg = skyAtmosphere(position, size, c, thermal, clarity, vitality, settle, neutralStyle);
    darkBg *= 1.0 - 0.24 * exp(-max(r - 0.96, 0.0) * 5.0) * (1.0 - settle);
    float3 darkOutside = darkBg + col * dens * 0.88 * brightness;

    float3 lightBg = lightSkyAtmosphere(position, size, c, thermal, clarity, vitality, settle);
    // 浅白底上的悬浮柔影（偏右下）
    float2 shadowDelta = q - float2(0.08, 1.18);
    float paperShadow = exp(-dot(shadowDelta * float2(0.85, 1.55), shadowDelta * float2(0.85, 1.55)) * 1.15)
                      * (0.10 + 0.07 * heavy) * (1.0 - settle);
    lightBg *= 1.0 - paperShadow;
    float lightSmokeAlpha = saturate(dens * mix(0.36, 0.62, heavy) * mix(0.75, 1.05, vitality));
    float3 lightOutside = mix(lightBg, inkCol, lightSmokeAlpha);

    float3 outside = mix(darkOutside, lightOutside, isLight);

    // 轻点微涟漪
    if (tapAge < 1.25) {
        float k = tapAge / 1.25;
        float ringR = 1.0 + (1.0 - sq(1.0 - k)) * 0.72;
        float ring = exp(-sq((r - ringR) * R / 2.8)) * (1.0 - k);
        outside = mix(outside + pureHue * ring * 0.26,
                      mix(outside, inkCol, ring * 0.34),
                      isLight);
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

        // 1. 球面透镜折射
        float refractStrength = mix(0.28, 0.68, clarity);
        float lensBend = 0.42 + 0.58 * (1.0 - z);
        float2 qr = q * (1.0 - lensBend * refractStrength);
        float2 screenR = c + qr * R;

        float densC = smokeField(qr, screenR, size, time, clarity, vitality, settle);
        float dispAmt = 0.032 * clarity * sq(rr);
        float densWarm = smokeField(qr * (1.0 - dispAmt), screenR, size, time, clarity, vitality, settle);
        float densCool = smokeField(qr * (1.0 + dispAmt), screenR, size, time, clarity, vitality, settle);

        // 深底折射
        float3 darkSeenBg = skyAtmosphere(screenR, size, c, thermal, clarity, vitality, settle, neutralStyle);
        float3 darkRefractedSmoke = float3(
            col.r * mix(densC, densWarm, 0.55),
            col.g * densC,
            col.b * mix(densC, densCool, 0.55)
        );
        float darkTransmission = mix(0.24, 0.76, clarity);
        float3 darkSeen = (darkSeenBg * 0.85 + darkRefractedSmoke * 1.05 * brightness) * darkTransmission;

        // 浅白底折射：黑玻璃中心能透出柔化的背景微光与烟影
        float3 lightSeenBg = lightSkyAtmosphere(screenR, size, c, thermal, clarity, vitality, settle);
        float3 lightRefractedOutside = mix(lightSeenBg, inkCol, saturate(densC * 0.55));
        float lightTransmission = mix(0.08, 0.30, clarity) * (1.0 - 0.55 * rr);
        float3 lightSeen = lightRefractedOutside * lightTransmission;

        float3 seen = mix(darkSeen, lightSeen, isLight);

        // 2. 黑玻璃本体吸收
        float3 darkGlassTint = mix(float3(0.015, 0.020, 0.022), pureHue * 0.06, 0.45);
        float3 lightGlassTint = mix(float3(0.045, 0.048, 0.052), inkCol * 0.14, 0.35);
        float3 body = mix(darkGlassTint, lightGlassTint, isLight) * mix(1.0, 0.55, smoothstep(0.55, 1.0, rr));

        // 3. 内部气韵光核
        float coreRadius = 0.16 + 0.26 * vitality;
        float core = exp(-dot(q - float2(0.0, 0.04), q - float2(0.0, 0.04)) / coreRadius);
        float3 coreCol = pureHue * (0.14 + 0.62 * vitality) * mix(1.0, 0.48, heavy) * core * mix(1.0, 0.82, isLight);

        // 4. 底部内部焦散亮弧
        float2 oppDir = normalize(float2(0.52, 0.60));
        float align = saturate(dot(normalize(q + float2(1e-5)), oppDir));
        float arcRadial = exp(-sq((rr - 0.74) / 0.15));
        float caustic = pow(align, 3.2) * arcRadial * clarity * (0.35 + 0.65 * vitality);
        float3 causticCol = mix(pureHue, float3(0.92, 0.97, 1.0), 0.35) * caustic * mix(0.52, 0.42, isLight);

        // 5. 发沉时球内起雾 → 磨砂感
        float fogN = 0.5 + 0.5 * fbm(q * 2.4 + float2(0.0, -time * 0.06));
        float fog = heavy * (0.35 + 0.65 * smoothstep(-0.45, 0.85, q.y)) * fogN;
        float3 fogCol = mix(col, float3(0.45, 0.50, 0.54), 0.52) * mix(0.42, 0.34, isLight) * fog;

        // 6. 方向性弱菲涅尔折射边（白底上用更细腻的天光反射，无死板描边）
        float fres = pow(1.0 - z, 3.4);
        float lightFace = 0.28 + 0.72 * saturate(dot(N.xy, L.xy) * 0.75 + 0.35);
        float backBounce = 0.25 + 0.75 * saturate(dot(N.xy, -L.xy));
        float3 darkRim = pureHue * fres * (0.28 * lightFace + 0.20 * backBounce) * mix(0.45, 1.0, clarity)
                       + float3(0.88, 0.94, 1.0) * fres * 0.09 * lightFace * clarity;
        float3 lightRim = mix(float3(0.78, 0.80, 0.82), pureHue, 0.35) * fres * (0.22 * lightFace + 0.12 * backBounce) * mix(0.40, 0.85, clarity);
        float3 rim = mix(darkRim, lightRim, isLight);

        // 7. 曲面窗光高光
        float ndh = max(dot(N, H), 0.0);
        float crispSpec = pow(ndh, mix(14.0, 96.0, clarity)) * mix(0.09, 0.42, clarity);
        float windowReflection = smoothstep(0.955, 0.988, ndh) * clarity * mix(0.20, 0.26, isLight);
        float softSheen = pow(ndh, 10.0) * mix(0.08, 0.05, clarity);
        float3 specCol = mix(float3(0.94, 0.98, 1.0), pureHue, 0.16)
                       * (crispSpec + windowReflection + softSheen);

        float3 orb = body + seen + coreCol + causticCol + fogCol + rim + specCol;
        result = mix(outside, orb, inside);
    }

    // 轻微抖动，避免渐变出现色带
    result += (hash21(position + fract(time)) - 0.5) / 255.0;
    return half4(half3(saturate(result)), 1.0h);
}

// MARK: - Concept C: 晴空昼光 + 无边界柔光气核 + 宽幅漫散柔雾（auraDiffusedMist）

/// 晴空昼光天幕：明亮、积极、中立，随寒热与清沉温柔过渡（偏寒为暮山蓝紫天色，发沉为江南烟雨薄阴，绝不暗黑压抑）。
static float3 daylightSky(float2 uv, float thermal, float clarity, float vitality) {
    float t = clamp(thermal, -1.0, 1.0);
    float heavy = 1.0 - clarity;

    // 上层天空色：偏寒清雅暮山蓝紫 ← 平和晴空天青蓝 → 偏热浅杏晚霞空
    const float3 coldTop    = float3(0.745, 0.760, 0.910);
    const float3 neutralTop = float3(0.770, 0.880, 0.945);
    const float3 warmTop    = float3(0.935, 0.825, 0.745);

    // 下层地平线晨光色：偏寒淡藕月白 ← 平和暖米白 → 偏热浅金晨霞
    const float3 coldBot    = float3(0.925, 0.918, 0.962);
    const float3 neutralBot = float3(0.972, 0.955, 0.918);
    const float3 warmBot    = float3(0.988, 0.935, 0.868);

    float3 topCol = t < 0.0 ? mix(neutralTop, coldTop, -t) : mix(neutralTop, warmTop, t);
    float3 botCol = t < 0.0 ? mix(neutralBot, coldBot, -t) : mix(neutralBot, warmBot, t);

    // 发沉时：过渡为清晰的雨前清雅薄阴（明度仍在 72%~87%，绝不脏黑，但与晴空一眼拉开差距）
    float3 overcastTop = mix(float3(0.715, 0.752, 0.792), topCol, 0.25);
    float3 overcastBot = mix(float3(0.848, 0.862, 0.875), botCol, 0.25);
    topCol = mix(topCol, overcastTop, heavy * 0.76);
    botCol = mix(botCol, overcastBot, heavy * 0.68);

    // 蓄能时微微沉静，保留温柔安静感
    float skyLift = mix(0.945, 1.0, vitality);
    float vGrad = smoothstep(0.0, 1.0, pow(saturate(uv.y), 0.90));
    return mix(topCol, botCol, vGrad) * skyLift;
}

/// 方案 C 光核色相：coreStyle 0 晨光暖玉（概念图 C）| 1 月白晴岚 | 2 晴空微青
static float3 diffusedCoreColor(float thermal, float coreStyle) {
    int s = int(round(coreStyle));
    float3 mid = float3(0.992, 0.845, 0.635);      // 0: 晨光暖玉（图 C 主感）
    if (s == 1) mid = float3(0.968, 0.958, 0.928); // 1: 月白晴岚（极简中性白光）
    if (s == 2) mid = float3(0.745, 0.895, 0.868); // 2: 晴空微青（淡青玉柔光）

    const float3 cold = float3(0.560, 0.545, 0.860); // 偏寒：清雅鸢尾蓝紫（与晴空底高辨识度，无病态冷感）
    const float3 warm = float3(0.975, 0.610, 0.355); // 偏热：晚霞蜜杏橘（温润散漫，不刺红报警）

    float t = clamp(thermal, -1.0, 1.0);
    return t < 0.0 ? mix(mid, cold, -t) : mix(mid, warm, t);
}

/// 柔雾云层阴影底色（赋予云雾 3D 体积感，绝非脏黑烟）
static float3 mistShadowTint(float thermal, float heavy) {
    const float3 coldShad    = float3(0.640, 0.648, 0.825); // 暮山紫灰云影
    const float3 neutralShad = float3(0.815, 0.878, 0.875); // 极淡天青玉影
    const float3 warmShad    = float3(0.900, 0.785, 0.700); // 暖霞薄影

    float t = clamp(thermal, -1.0, 1.0);
    float3 c = t < 0.0 ? mix(neutralShad, coldShad, -t) : mix(neutralShad, warmShad, t);
    // 发沉时云底更饱满、略加深成洁净雨云色，同时保留寒热色倾向
    float3 rainCloud = mix(float3(0.575, 0.625, 0.688), c * 0.82, 0.42);
    return mix(c, rainCloud, heavy * 0.85);
}

[[ stitchable ]] half4 auraDiffusedMist(float2 position, half4 color,
                                        float2 size, float time,
                                        float thermal, float clarity, float vitality,
                                        float2 orbCenter, float orbRadius,
                                        float settle, float tapAge,
                                        float coreStyle) {
    float heavy = 1.0 - clarity;
    float2 uv = position / max(size, float2(1.0));

    // 呼吸：蓄能慢而轻，饱满深而舒展
    float period = 7.8 - vitality * 3.2;
    float breath = sin(time * 6.2831853 / period);
    float R = orbRadius * (0.88 + 0.24 * vitality) * (1.0 + breath * (0.022 + 0.048 * vitality));

    // 重心：清透轻盈上浮，发沉明显往下沉落（视觉上立刻感到“沉下来了”）
    float gravityDrop = mix(-0.14, 0.56, heavy) * orbRadius;
    float2 c = orbCenter + float2(
        sin(time * 0.26) * orbRadius * (0.02 + 0.03 * clarity),
        gravityDrop + sin(time * 0.50) * orbRadius * (0.015 + 0.035 * clarity)
    );
    float2 q = (position - c) / max(R, 1.0);

    // ── 1. 晴空昼光 / 江南烟雨薄阴背景 ──
    float3 sky = daylightSky(uv, thermal, clarity, vitality);

    // ── 2. 双层域扭曲自然柔雾场（零几何边界）──
    float flowSpeed = mix(0.08, 0.28, clarity); // 发沉明显变慢变黏
    float riseDir = mix(-0.85, 1.0, clarity);   // 清透轻快上飘，发沉缓慢下沉
    float driftY = riseDir * flowSpeed * time;
    float driftX = sin(time * 0.08) * 0.22;

    float2 p = q * float2(0.58, 0.74) + float2(driftX, driftY);
    float2 w1 = float2(
        fbm(p + float2(0.0, driftY * 0.4)),
        fbm(p + float2(4.7, 2.1) - float2(0.0, driftY * 0.3))
    );
    float2 w2 = float2(
        fbm(p * 1.15 + (w1 - 0.5) * 1.9 + float2(2.3, 7.8)),
        fbm(p * 1.15 + (w1 - 0.5) * 1.9 + float2(8.1, 3.4))
    );

    float mistBase = fbm(p * 1.05 + (w2 - 0.5) * 2.1);
    float mistFine = fbm(p * 2.15 + (w2 - 0.5) * 2.4 + float2(0.0, driftY * 0.2));
    float mistTex = smoothstep(0.20, 0.82, mistBase) * 0.74
                  + smoothstep(0.36, 0.88, mistFine) * 0.34;

    // 噪声揉散的空间坐标：彻底消除任何圆形/椭圆轮廓
    float2 qm = q + (w1 - 0.5) * 0.95;

    // 横向舒展云翼（呼应图 C 宽幅漫散雾的呼吸伸展感）
    float wingSpreadX = mix(1.45, 2.65, vitality);
    float wingSpreadY = mix(1.05, 1.65, vitality);
    float wideWings = exp(-sq(qm.x / wingSpreadX) - sq((qm.y - 0.08) / wingSpreadY));

    // 清透时向上轻轻舒展的晨雾
    float2 upQ = qm - float2(0.0, -0.78);
    float risingMist = exp(-sq(upQ.x / 1.55) - sq(upQ.y / 1.65)) * clarity * (0.48 + 0.42 * vitality);

    // 发沉时在下半部大面积聚拢的温柔低云床
    float2 lowQ = qm - float2(0.0, 0.65);
    float settlingMist = exp(-sq(lowQ.x / 2.65) - sq(lowQ.y / 1.25)) * heavy * 1.55;

    // 上滑牵引与屏幕两侧氛围云气
    float down = max(qm.y, 0.0);
    float trail = exp(-sq(qm.x / 1.25)) * exp(-down / (1.2 + settle * 4.2))
                * smoothstep(-0.35, 0.45, qm.y)
                * saturate(settle * (1.0 - settle) * 4.0);

    float edgeNoise = (w1.x - 0.5) * 0.24;
    float leftEdge = smoothstep(0.48 + edgeNoise, -0.05, uv.x);
    float rightEdge = smoothstep(0.52 + edgeNoise, 1.05, uv.x);
    float sideEdge = pow(max(leftEdge, rightEdge), 1.35);
    float sideFlow = 0.65 + 0.35 * sin(uv.y * 4.0 - driftY * 1.3);
    float sideMist = sideEdge * sideFlow * (0.14 + 0.72 * settle) * (0.55 + 0.45 * vitality);

    float backMask = (wideWings * 0.90 + risingMist + settlingMist) * (1.0 - 0.78 * settle)
                   + trail * 0.55 + sideMist;
    float backDensity = saturate(mistTex * backMask * mix(0.84, 1.32, heavy));

    // 柔雾受光面与云底薄影：发沉时云底阴影占比明显增加，呈现温柔厚云层
    float3 mistLit = mix(float3(0.996, 0.992, 0.982), float3(0.915, 0.925, 0.935), heavy * 0.65);
    float3 mistShad = mistShadowTint(thermal, heavy);
    float shadowMix = saturate(
        smoothstep(-0.55, 0.95, qm.y) * mix(0.28, 0.92, heavy)
        * smoothstep(0.24, 0.74, mistBase)
        + heavy * 0.28
    );
    float3 backMistCol = mix(mistLit, mistShad, shadowMix);

    float3 canvas = mix(sky, backMistCol, saturate(backDensity * mix(0.68, 0.92, heavy)));

    // ── 3. 无棱角柔光气核（清透时大幅漫散放光；发沉时收拢闷在云纱里）──
    float2 qCore = q + (w1 - 0.5) * 0.38 + (w2 - 0.5) * 0.16;
    float r2 = dot(qCore, qCore);

    float3 coreHue = diffusedCoreColor(thermal, coreStyle);
    float3 coreCenterBright = mix(coreHue, float3(1.0, 0.992, 0.975), 0.34);

    // 宽幅外漫散光晕：清透饱满大面积铺开，发沉明显收窄
    float outerReach = mix(0.95, 2.85, vitality) * mix(0.55, 1.15, clarity);
    float outerBloom = exp(-r2 / outerReach);

    // 柔亮气核主体（完全无边界线，自然向四周融解）
    float heartReach = mix(0.38, 0.80, vitality) * mix(0.70, 1.08, clarity);
    float heart = exp(-r2 / heartReach);

    // 内芯微透亮光心
    float innerHeart = exp(-r2 / (heartReach * 0.34));

    // 饱满清透时明亮舒展，发沉蓄能时收束柔和（同时保留足够的色相辨识度）
    float corePresence = mix(0.52, 0.98, vitality) * mix(0.62, 1.0, clarity) * (1.0 - 0.85 * settle);

    float3 warmHaloTint = mix(float3(1.0, 0.992, 0.97), coreHue, mix(0.45, 0.62, abs(thermal)));
    canvas = mix(canvas, warmHaloTint, saturate(outerBloom * 0.56 * corePresence));
    canvas = mix(canvas, coreHue, saturate(heart * 0.78 * corePresence));
    canvas = mix(canvas, coreCenterBright, saturate(innerHeart * 0.44 * corePresence * clarity));

    // ── 4. 前景轻纱薄云（清透时极薄；发沉时厚云纱明显裹住光核，呈现“云里藏光”的发沉感）──
    float2 pf = q * 1.05 + float2(-driftX * 0.8, driftY * 1.35) + float2(3.1, 6.4);
    float frontNoise = fbm(pf + (w2 - 0.5) * 1.85);
    float frontWisp = smoothstep(mix(0.34, 0.18, heavy), 0.82, frontNoise);
    float frontEnvelope = exp(-r2 / mix(1.75, 2.60, heavy)) * (1.0 - 0.75 * settle);
    float frontVeilAlpha = frontWisp * frontEnvelope
                         * (mix(0.20, 0.80, heavy) * (0.55 + 0.45 * smoothstep(-0.65, 0.75, q.y)));
    float3 frontVeilCol = mix(mistLit, mistShad, mix(0.22, 0.72, heavy));
    canvas = mix(canvas, frontVeilCol, saturate(frontVeilAlpha));

    // ── 5. 轻点漫散光波（无硬线条，一圈向外柔和漾开的亮雾波）──
    if (tapAge < 1.35) {
        float k = tapAge / 1.35;
        float waveR = 0.25 + (1.0 - sq(1.0 - k)) * 1.85;
        float dist = length(qCore);
        float softWave = exp(-sq((dist - waveR) / (0.28 + k * 0.22))) * (1.0 - k);
        float3 waveCol = mix(float3(1.0, 0.995, 0.98), coreHue, 0.35);
        canvas = mix(canvas, waveCol, saturate(softWave * 0.45));
    }

    // 轻微抖动，防止浅色细腻渐变出现色带
    canvas += (hash21(position + fract(time)) - 0.5) / 255.0;
    return half4(half3(saturate(canvas)), 1.0h);
}
