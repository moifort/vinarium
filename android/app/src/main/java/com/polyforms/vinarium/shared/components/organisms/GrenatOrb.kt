package com.polyforms.vinarium.shared.components.organisms

import com.polyforms.vinarium.shared.components.styles.Vinarium

import android.graphics.RuntimeShader
import android.os.Build
import androidx.annotation.RequiresApi
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.everyEffectFrame
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import kotlin.math.PI

/**
 * The garnet orb of a reading: the iOS Metal loop (GrenatOrbShader.swift) ported line for line to AGSL,
 * one 14-second seamless loop. Only the sphere, `size` wide, takes a place in the layout; its halo,
 * 1.76 times as wide, spills over what surrounds it. Reduce Motion holds its first pose. Before
 * Android 13, which has no runtime shaders, a spinner stands in for it.
 */
@Composable
fun GrenatOrb(modifier: Modifier = Modifier, size: Dp = 200.dp) {
    Box(modifier.size(size).clearAndSetSemantics {}, contentAlignment = Alignment.Center) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ShaderOrb(size * 1.76f)
        } else {
            CircularProgressIndicator(color = Vinarium.colors.wineInk)
        }
    }
}

private const val PERIOD_SECONDS = 14f
private const val FIRST_PHASE = 0.10f

@RequiresApi(Build.VERSION_CODES.TIRAMISU)
@Composable
private fun ShaderOrb(drawn: Dp) {
    val shader = remember { RuntimeShader(GRENAT_ORB_AGSL) }
    val brush = remember(shader) { ShaderBrush(shader) }
    val still = reduceMotion()
    var phase by remember { mutableFloatStateOf(FIRST_PHASE) }
    LaunchedEffect(still) {
        if (still) {
            phase = FIRST_PHASE
            return@LaunchedEffect
        }
        val start = withFrameNanos { it }
        everyEffectFrame { now ->
            val turn = (((now - start) / 1e9f) / PERIOD_SECONDS) % 1f
            phase = (FIRST_PHASE + turn * 2f * PI.toFloat()) % (2f * PI.toFloat())
        }
    }
    Canvas(Modifier.requiredSize(drawn)) {
        shader.setFloatUniform("size", size.width, size.height)
        shader.setFloatUniform("t", phase)
        drawRect(brush)
    }
}

/**
 * The fragment shader. AGSL has no `fwidth`: the anti-aliasing width of the sheets' edges is
 * worked out from the size of one pixel in the orb's units instead.
 */
private const val GRENAT_ORB_AGSL = """
uniform float2 size;
uniform float t;

const float3 tint = float3(0.0, 0.0, 1.0);

float2x2 rot(float a) {
    float c = cos(a);
    float s = sin(a);
    return float2x2(c, s, -s, c);
}

float bell(float x) { return exp(-x * x); }

float high(float x, float n) { return pow(max(x, 0.0), n); }

float3 dye(float x) {
    float3 a = float3(.11, .38, 1.);
    float3 b = float3(.28, 1., 1.);
    float3 c = float3(.49, .24, 1.);
    float3 d = float3(1., .31, .64);
    a = a * tint.x + float3(.04, .31, .89) * tint.y + float3(.45, .047, .39) * tint.z;
    b = b * tint.x + float3(.18, .95, .99) * tint.y + float3(.65, .48, 1.) * tint.z;
    c = c * tint.x + float3(.35, .68, 1.) * tint.y + float3(1., .085, .36) * tint.z;
    d = d * tint.x + float3(.71, .96, 1.) * tint.y + float3(1., .69, .45) * tint.z;
    float3 m = mix(mix(a, b, .5 + .5 * cos(x)), mix(c, d, .5 + .5 * sin(x + .25)),
                   smoothstep(-.8, .85, sin(x * .5 + .32)));
    return pow(max(m, float3(0.0)), float3(1.58));
}

half4 main(float2 fragCoord) {
    float2 uv = float2(fragCoord.x / size.x * 2. - 1., 1. - fragCoord.y / size.y * 2.);
    float pixel = 2. * 1.76 / size.x;
    float2 p = uv * 1.76;
    p.y -= .03 * sin(t * 2.);
    float phi = atan(p.y, p.x);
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
        float3 ray = refract(float3(0., 0., -1.), N, .74);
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
            float edge = bell(f / max(.005 + .017 * depth * depth, .7 * 2.5 * pixel));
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
    return half4(half3(rgb * alpha), half(alpha));
}
"""

@Preview(showBackground = true)
@Composable
private fun GrenatOrbPreview() = PreviewSurface(dark = true) {
    Box(Modifier.size(400.dp).background(Color.Black), contentAlignment = Alignment.Center) { GrenatOrb() }
}
