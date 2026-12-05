// Jade & Tide cursor trail for Ghostty: when the cursor jumps (a new line, a click, a search),
// a short jade-to-gold streak follows it and fades in 0.2 s. Typing (short moves) draws nothing.
// Uses Ghostty's cursor uniforms (iCurrentCursor, iPreviousCursor, iTimeCursorChange).
const float DURATION = 0.20;
const vec3 JADE = vec3(0.365, 0.733, 0.651);
const vec3 GOLD = vec3(0.843, 0.706, 0.416);

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-4), 0.0, 1.0);
    return length(pa - ba * h);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    // the cursor rectangles: xy = top-left corner, z = width, w = height (downwards)
    vec2 cur = iCurrentCursor.xy + vec2(iCurrentCursor.z, -iCurrentCursor.w) * 0.5;
    vec2 prev = iPreviousCursor.xy + vec2(iPreviousCursor.z, -iPreviousCursor.w) * 0.5;
    float t = clamp((iTime - iTimeCursorChange) / DURATION, 0.0, 1.0);
    float alpha = 0.0;
    if (t < 1.0 && distance(cur, prev) > iCurrentCursor.z * 3.0) {
        vec2 tail = mix(prev, cur, t * t);               // the tail catches up with the cursor
        float d = segment(fragCoord, tail, cur);
        float width = iCurrentCursor.w * 0.32;
        float along = clamp(distance(fragCoord, tail) / max(distance(tail, cur), 1.0), 0.0, 1.0);
        alpha = (1.0 - smoothstep(width - 1.0, width + 1.0, d)) * (1.0 - t) * (0.25 + 0.45 * along);
    }
    vec3 streak = mix(JADE, GOLD, 0.5 + 0.5 * sin(iTime * 2.0));
    fragColor = vec4(mix(base.rgb, streak, alpha), base.a);
}
