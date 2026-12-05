// Jade & Tide glow for Ghostty: a soft halo around bright text and the cursor, like light on
// water. Light: 16 samples a pixel. Remove the custom-shader line of assets/ghostty/config to turn
// it off.
const float RADIUS = 1.6;      // in pixels, between two rings of samples
const float STRENGTH = 0.32;   // how strong the halo is

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 color = texture(iChannel0, uv);
    vec2 px = 1.0 / iResolution.xy;
    vec3 glow = vec3(0.0);
    float total = 0.0;
    for (int i = 0; i < 8; i++) {
        float a = 6.2831853 * float(i) / 8.0;
        vec2 dir = vec2(cos(a), sin(a));
        for (int r = 1; r <= 2; r++) {
            vec3 s = texture(iChannel0, uv + dir * RADIUS * float(r) * px).rgb;
            float lum = dot(s, vec3(0.299, 0.587, 0.114));
            float w = 1.0 / float(r);
            glow += s * smoothstep(0.45, 0.95, lum) * w;
            total += w;
        }
    }
    fragColor = vec4(color.rgb + glow / total * STRENGTH, color.a);
}
