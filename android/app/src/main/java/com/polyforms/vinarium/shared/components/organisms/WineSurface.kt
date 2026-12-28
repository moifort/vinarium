package com.polyforms.vinarium.shared.components.organisms

import android.graphics.RuntimeShader
import android.os.Build
import androidx.annotation.RequiresApi
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.everyEffectFrame
import com.polyforms.vinarium.shared.components.styles.reduceMotion

/**
 * Red wine seen from very close, filling the view: a height field of warped noise, slowly moving. The
 * shader of `WineSurface.swift`, line for line in AGSL. Before Android 13, which has no runtime
 * shaders, a still gradient of the same reds; with animations off, the wine holds still.
 */
@Composable
fun WineSurface(modifier: Modifier = Modifier) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        MovingWine(modifier)
    } else {
        Box(modifier.background(Brush.radialGradient(listOf(Color(0xFFA5232F), Color(0xFF4A0710), Color(0xFF1C0205)))))
    }
}

@RequiresApi(Build.VERSION_CODES.TIRAMISU)
@Composable
private fun MovingWine(modifier: Modifier) {
    val shader = remember { RuntimeShader(WINE_AGSL) }
    val brush = remember(shader) { ShaderBrush(shader) }
    val isStill = reduceMotion() || LocalInspectionMode.current
    var time by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(isStill) {
        if (isStill) return@LaunchedEffect
        val start = withFrameNanos { it }
        everyEffectFrame { time = (it - start) / 1e9f }
    }
    Canvas(modifier) {
        shader.setFloatUniform("size", size.width, size.height)
        shader.setFloatUniform("time", time)
        drawRect(brush)
    }
}

private const val WINE_AGSL = """
uniform float2 size;
uniform float time;

float hash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + float2(1.0, 0.0)), f.x),
               mix(hash(i + float2(0.0, 1.0)), hash(i + float2(1.0, 1.0)), f.x), f.y);
}

float fbm(float2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    for (int octave = 0; octave < 5; octave++) {
        value += amplitude * noise(p);
        p = p * 2.03 + float2(1.7, 9.2);
        amplitude *= 0.5;
    }
    return value;
}

// Noise warped twice by noise: the surface folds like a liquid rather than scrolling.
float surface(float2 p, float t) {
    float2 q = float2(fbm(p * 0.7 + float2(0.0, t * 0.05)), fbm(p * 0.7 + float2(5.2, -t * 0.04)));
    float2 r = float2(fbm(p + q * 1.6 + float2(t * 0.03, 1.3)), fbm(p + q * 1.6 + float2(8.3, -t * 0.025)));
    return fbm(p + r * 1.3);
}

half4 main(float2 position) {
    float2 uv = position / size;
    float2 p = float2(position.x - 0.5 * size.x, 0.5 * size.y - position.y) / size.y * 1.6;
    float e = 0.004;
    float h = surface(p, time);
    float hx = surface(p + float2(e, 0.0), time);
    float hy = surface(p + float2(0.0, e), time);
    float3 n = normalize(float3(-(hx - h) / e * 0.144, -(hy - h) / e * 0.144, 1.0));
    float3 garnet = mix(float3(0.75, 0.06, 0.13), float3(0.82, 0.16, 0.09), 0.35);
    float3 wine = mix(float3(0.02, 0.0, 0.005), float3(0.55, 0.03, 0.08), smoothstep(0.33, 0.66, h));
    wine = mix(wine, garnet, clamp(pow(1.0 - n.z, 1.5) * 1.6 * smoothstep(0.35, 0.8, h), 0.0, 1.0));
    float vignette = 1.0 - smoothstep(0.25, 1.25, length((uv - 0.5) * float2(1.0, 1.6)));
    wine *= 0.55 + 0.45 * vignette;
    return half4(half3(pow(wine, float3(0.4545))), 1.0);
}
"""

@Preview
@Composable
private fun WineSurfacePreview() = PreviewSurface(dark = true) { WineSurface(Modifier.size(200.dp, 400.dp)) }
