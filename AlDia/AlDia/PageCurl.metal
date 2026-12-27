#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Enrolla la hoja hacia arriba alrededor de un cilindro y la pasa por detrás de las anillas.
// page = origen (x, y) y tamaño (ancho, alto) de la hoja dentro de la capa, en puntos.
// g = avance, de 0 (plana) a 1 (ya pasó).

static half4 pageColor(SwiftUI::Layer layer, float2 q, float4 page) {
    if (q.x < 0 || q.y < 0 || q.x > page.z || q.y > page.w) return half4(0);
    return layer.sample(q + page.xy);
}

// Perspectiva: el papel levantado se ve un poco más ancho.
static float2 widen(float2 p, float z, float width) {
    p.x = width * 0.5 + (p.x - width * 0.5) / (1 + z / 900);
    return p;
}

[[ stitchable ]] half4 pageCurl(float2 position, SwiftUI::Layer layer, float4 page, float g, half4 back) {
    float2 p = position - page.xy;
    float W = page.z, H = page.w;

    // Al final, la parte que asoma por encima se aplasta: está cayendo hacia atrás.
    float k = 1 - smoothstep(0.74, 1.0, g);
    float y0 = p.y;
    if (p.y < 0) p.y /= max(k, 0.001);

    // Eje del cilindro, algo inclinado mientras sube.
    float th = 0.085 * smoothstep(0.0, 0.12, g) * (1 - smoothstep(0.45, 0.74, g));
    float2 n = float2(sin(th), cos(th));
    float r = mix(5.0, H * 0.17, smoothstep(0.0, 0.6, g)) * (1 - 0.92 * smoothstep(0.72, 0.95, g));
    float c = (H * n.y + W * n.x) * (1 - clamp(g / 0.74, 0.0, 1.0));
    float t = dot(p, n), x = t - c;

    // Reverso: la parte que ya dio la vuelta queda encima.
    if (x <= r) {
        float d = x > 0 ? r * (M_PI_F - asin(x / r)) : M_PI_F * r - x;
        float z = x > 0 ? r * (1 + sqrt(max(0.0, 1 - x * x / (r * r)))) : 2 * r;
        half a = pageColor(layer, widen(p, z, W) + n * (c + d - t), page).a;
        if (a > 0.01h) {
            float s = x > 0 ? mix(1.0, 0.76, (x / r) * (x / r)) : 1 - 0.05 * smoothstep(0.0, H * 0.5, -x);
            return half4(back.rgb * half(s), 1) * a;
        }
        // Anverso: plano, o empezando a subir por el cilindro.
        d = x > 0 ? r * asin(x / r) : x;
        z = x > 0 ? r - sqrt(max(0.0, r * r - x * x)) : 0;
        half4 f = pageColor(layer, widen(p, z, W) + n * (c + d - t), page);
        if (f.a > 0.01h) {
            if (x <= 0 && y0 < 14) return half4(0); // deja ver las anillas
            return half4(f.rgb * half(x > 0 ? 1 - 0.3 * x / r : 1.0), f.a);
        }
    }
    // Sombra sobre la hoja de abajo.
    if (y0 < 0) return half4(0);
    half sh = pageColor(layer, p, page).a * half(0.26 * exp(-max(0.0, x - r) / (6 + r * 0.7)) * smoothstep(0.0, 0.1, g) * k);
    return half4(0, 0, 0, sh);
}
