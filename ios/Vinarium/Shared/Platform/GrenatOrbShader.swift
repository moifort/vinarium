import Foundation

/// The Metal source of the scan orb: a line-for-line port of the validated mockup's
/// WebGL shader (`build/ui-drafts/Vinarium-Orbe.html`), Grenat tint fixed to (0, 0, 1),
/// pointer drift dropped. Every time term is a whole multiple of `t`, so `t` running
/// over 0...2π is one seamless loop. Compiled at run time by the device's Metal
/// compiler (`GrenatOrbMetalView`), which keeps the build free of the separate Metal
/// toolchain download that a `.metal` file would require here and on the CI runner.
enum GrenatOrbShader {
    static let source = #"""
#include <metal_stdlib>
using namespace metal;

namespace grenat {

constant float3 tint = float3(0.0, 0.0, 1.0);

float2x2 rot(float a) {
    float c = cos(a), s = sin(a);
    return float2x2(float2(c, s), float2(-s, c));
}

float bell(float x) { return exp(-x * x); }

float high(float x, float n) { return pow(max(x, 0.0), n); }

float3 dye(float x) {
    float3 a = float3(.11, .38, 1.), b = float3(.28, 1., 1.), c = float3(.49, .24, 1.), d = float3(1., .31, .64);
    a = a * tint.x + float3(.04, .31, .89) * tint.y + float3(.45, .047, .39) * tint.z;
    b = b * tint.x + float3(.18, .95, .99) * tint.y + float3(.65, .48, 1.) * tint.z;
    c = c * tint.x + float3(.35, .68, 1.) * tint.y + float3(1., .085, .36) * tint.z;
    d = d * tint.x + float3(.71, .96, 1.) * tint.y + float3(1., .69, .45) * tint.z;
    float3 m = mix(mix(a, b, .5 + .5 * cos(x)), mix(c, d, .5 + .5 * sin(x + .25)),
                   smoothstep(-.8, .85, sin(x * .5 + .32)));
    return pow(max(m, float3(0.0)), float3(1.58));
}

}  // namespace grenat

struct OrbVertex {
    float4 position [[position]];
    float2 uv;
};

struct OrbUniforms {
    float time;
};

/// One triangle that covers the whole view, as in the mockup's WebGL vertex shader.
vertex OrbVertex grenatOrbVertex(uint id [[vertex_id]]) {
    float2 uv = float2(id == 1 ? 3. : -1., id == 2 ? 3. : -1.);
    OrbVertex out;
    out.position = float4(uv, 0., 1.);
    out.uv = uv;
    return out;
}

/// `time` is the loop phase in radians (0...2π).
fragment half4 grenatOrbFragment(OrbVertex in [[stage_in]], constant OrbUniforms &uniforms [[buffer(0)]]) {
    using namespace grenat;
    float t = uniforms.time;
    float2 p = in.uv * 1.76;
    p.y -= .03 * sin(t * 2.);
    float phi = atan2(p.y, p.x);
    float rad = length(p);
    float R = .98 + .026 * sin(phi * 3. - t * 3.) + .014 * cos(phi * 5. + t * 2.)
            + .021 * sin(phi * 2. + t * 3.) + .01 * cos(4. * t);
    float r = rad / R;
    float3 ambient = dye(2. * phi + 2. * t - .45);
    float3 halo = .12 * ambient * bell((r - .94) * 3.3) + .025 * float3(.32, .44, 1.) * bell(r * 1.05);
    float3 col = halo;

    if (r < 1.012) {
        float z = sqrt(max(.0, 1. - r * r));
        float2 xy = p / R;
        float slope = (.078 * cos(phi * 3. - t * 3.) - .07 * sin(phi * 5. + t * 2.) + .042 * cos(phi * 2. + t * 3.));
        float3 N = normalize(float3(xy - float2(-xy.y, xy.x) * slope * r * r, z));
        float3 ray = refract(float3(0, 0, -1), N, .74);
        float2 q = xy + ray.xy * .6 * z;
        q *= 1. + .35 * (1. - z) - .13 * bell((r - .932) * 13.);
        q += .062 * sin(3.2 * q.yx + float2(2. * t, -t)) * r;
        q = rot(.36 * sin(4. * r - 2. * t)) * q;
        q = rot(-.35 + .32 * sin(t) + .14 * sin(2. * t)) * q;
        float3 v = .042 * float3(.43, .64, 1.) + .13 * ambient * pow(max(1. - z, 0.), 1.3);
        for (int i = 0; i < 5; i++) {
            float k = float(i);
            float phase = t * 2. + 1.26 * k;
            float2 u = rot(.56 * sin(phase + .6) + .63 * cos(k * 1.31) + .16 * cos(t * 3. + k)) * q;
            float x = u.x;
            float y = u.y;
            float f = y - .33 * sin(x * 3.15 + phase) - .13 * cos(x * 4.8 - t * 3. + k * 1.7)
                    - .23 * sin(phase + .55) - .22 * x * x * cos(phase) - .055 * sin(6. * y + phase);
            float depth = .5 + .5 * sin(x * 2.7 + phase + .25 * y);
            float w = .012 + .084 * depth * depth;
            float l = .17 + .83 * high(.5 + .5 * cos(3.1 * x + 1.6 * k - t * 2.), 1.3);
            float3 tone = dye(2.4 * x + 2.6 * k + 2. * t + 1.9 * y);
            float body = .62 * bell((f - .085) / (.17 + .11 * depth)) + .046 * bell(f / .46);
            float fold = .6 * bell(f / (w * 1.55)) + .35 * bell((f + .044) / (.08 + w));
            float edge = bell(f / max(.005 + .017 * depth * depth, .7 * fwidth(f)));
            float caustic = .45 * bell((f - .035 - .055 * depth) / (.008 + w * .3));
            float sheet = smoothstep(-w * .6, w * .6, f);
            v *= 1. - .68 * sheet * bell(f / .16);
            body *= .16 + 1.17 * sheet;
            float sheen = bell((f - .062) / (.034 + w)) * high(.5 + .5 * cos(x * 4.4 - t * 3. + k), 5.);
            v += float3(.69, .85, .98) * sheen * .7 * (1. - depth);
            fold += .72 * bell((f + .085 + .12 * depth) / (.023 + w)) * bell((x + .38 * cos(phase)) * 2.2);
            v += l * (tone * (body + fold + .35 * edge + caustic) + float3(.85, .96, 1.) * edge * .97);
        }
        float3 V = reflect(float3(0., 0., -1.), N);
        V.xy = rot(.24 * sin(2. * t)) * V.xy;
        float rim = 1. - z;
        float3 frost = mix(ambient, float3(.83, .94, 1.), .49);
        v *= .58 + .51 * z;
        v += frost * (.11 * bell((r - .87) * 9.) + .42 * bell((r - .966) * 52.));
        float fres = high(rim, 3.);
        v = mix(v, ambient * .22, .78 * bell((r - .984) * 105.));
        v += frost * (fres * 1.64);
        float key = dot(V, normalize(float3(-.57, .82, -.14)));
        float strip = dot(V, normalize(float3(.58, .42, .25)));
        float side = dot(V, normalize(float3(.85, -.68, -.34)));
        v += float3(.83, .94, 1.) * (.25 * high(key, 5.) + 1.6 * high(key, 9.) * bell(strip * 15.) + .86 * high(side, 29.));
        float spark = high(cos(phi - 2.22 - .38 * sin(t * 2.)), 8.);
        float foot = high(cos(phi + .94 + .45 * cos(t * 2.)), 11.);
        v += float3(.91, .97, 1.) * (spark + foot) * (1.55 * bell((r - .922) * 74.) + 1.44 * bell((r - .892) * 27.));
        v += float3(.84, .9, 1.) * high(side, 39.) * bell((strip + .07) * 12.);
        v += float3(.49, .81, 1.) * high(cos(phi - 3.54 + .33 * sin(t * 2.)), 18.) * 2.31 * bell((r - .989) * 48.);
        v += float3(.77, .93, 1.) * (.14 + .68 * high(sin(phi * 3. + t * 2.), 2.)) * bell((r - .942) * 125.);
        v += .4 * ambient * bell((r - .75) * 5.) * high(-N.y, 2.);
        col = mix(halo, v, 1. - smoothstep(.994, 1.003, r));
    }
    col = 1. - exp(-col * 1.56);
    float3 rgb = pow(max(col, float3(.0)), float3(1.015));
    float alpha = 1. - smoothstep(.994, 1.006, r) * (1. - .175 * bell((r - .998) * 5.5));
    // The layer composites premultiplied colour; the mockup's canvas was straight alpha.
    return half4(half3(rgb * alpha), half(alpha));
}
"""#
}
