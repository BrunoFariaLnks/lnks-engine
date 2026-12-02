// LNKS Engine picture modes for wide monitors (Smart Fill, Smart Fill+ Memory, Ambient, Panorama) with auto
// letterbox crop. The engine renders the stream stretched to the whole window and runs these passes on the
// OUTPUT stage. The last pass rebuilds the picture: an undistorted (or gently widened) centre at full height and
// sides filled with the game's own blurred, colour matched light. LNKS_MODE is replaced when the engine loads
// the file: 0 Smart Fill, 1 Smart Fill+ Memory, 2 Ambient, 3 Panorama.
// Licensed like the rest of LNKS Engine: GNU AGPL v3 with the OpenSSL exception.

//!BUFFER LNKSSTATE
//!VAR float bar
//!VAR float delta
//!VAR float prof[128]
//!VAR vec4 grid[5120]
//!VAR vec4 mem[10240]
//!STORAGE

//!HOOK OUTPUT
//!BIND HOOKED
//!SAVE LNKSA
//!WIDTH HOOKED.w 8 /
//!HEIGHT HOOKED.h 8 /
//!DESC LNKS fill: reduce 1
vec4 hook() {
    // 4x4 bilinear taps cover the 8x8 block under this texel.
    vec4 s = vec4(0.0);
    for (int j = 0; j < 4; j++)
        for (int i = 0; i < 4; i++)
            s += HOOKED_tex(HOOKED_pos + (vec2(i, j) - 1.5) * 2.0 * HOOKED_pt);
    return s / 16.0;
}

//!HOOK OUTPUT
//!BIND LNKSA
//!SAVE LNKSB
//!WIDTH LNKSA.w 4 /
//!HEIGHT LNKSA.h 4 /
//!DESC LNKS fill: reduce 2
vec4 hook() {
    vec4 s = vec4(0.0);
    for (int j = 0; j < 2; j++)
        for (int i = 0; i < 2; i++)
            s += LNKSA_tex(LNKSA_pos + (vec2(i, j) - 0.5) * 2.0 * LNKSA_pt);
    return s / 4.0;
}

//!HOOK OUTPUT
//!BIND LNKSB
//!SAVE LNKSH
//!WIDTH LNKSB.w
//!HEIGHT LNKSB.h
//!DESC LNKS fill: blur h
vec4 hook() {
    const float w[5] = float[](0.2270270, 0.1945946, 0.1216216, 0.0540540, 0.0162162);
    vec4 s = LNKSB_tex(LNKSB_pos) * w[0];
    for (int i = 1; i < 5; i++) {
        vec2 o = vec2(float(i) * 1.6 * LNKSB_pt.x, 0.0);
        s += (LNKSB_tex(LNKSB_pos + o) + LNKSB_tex(LNKSB_pos - o)) * w[i];
    }
    return s;
}

//!HOOK OUTPUT
//!BIND LNKSH
//!SAVE LNKSC
//!WIDTH LNKSH.w
//!HEIGHT LNKSH.h
//!DESC LNKS fill: blur v
vec4 hook() {
    const float w[5] = float[](0.2270270, 0.1945946, 0.1216216, 0.0540540, 0.0162162);
    vec4 s = LNKSH_tex(LNKSH_pos) * w[0];
    for (int i = 1; i < 5; i++) {
        vec2 o = vec2(0.0, float(i) * 1.6 * LNKSH_pt.y);
        s += (LNKSH_tex(LNKSH_pos + o) + LNKSH_tex(LNKSH_pos - o)) * w[i];
    }
    return s;
}

//!HOOK OUTPUT
//!BIND LNKSA
//!BIND LNKSB
//!BIND LNKSSTATE
//!SAVE LNKSS
//!WIDTH 1
//!HEIGHT 1
//!COMPUTE 1 1
//!DESC LNKS fill: scene state
// One thread: letterbox detection and, for Memory, the camera pan since the last frame.
float lnks_luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
void hook() {
    // Letterbox: count dark rows from the top and from the bottom.
    int top = 0, bottom = 0;
    bool top_open = true, bottom_open = true;
    for (int r = 0; r < 64; r++) {
        float mt = 0.0, mb = 0.0;
        for (int i = 0; i < 24; i++) {
            float u = 0.05 + 0.9 * (float(i) + 0.5) / 24.0;
            mt = max(mt, lnks_luma(LNKSA_tex(vec2(u, (float(r) + 0.5) / 128.0)).rgb));
            mb = max(mb, lnks_luma(LNKSA_tex(vec2(u, 1.0 - (float(r) + 0.5) / 128.0)).rgb));
        }
        if (top_open && mt < 0.035) top++; else top_open = false;
        if (bottom_open && mb < 0.035) bottom++; else bottom_open = false;
    }
    float b = float(min(top, bottom)) / 128.0;
    // Real cinema bars are between 8 % and 20 % of the height on each side; a dark scene is not a bar.
    float target = (b >= 0.08 && b <= 0.2) ? b - 0.004 : 0.0;
    bar = mix(bar, target, target > bar ? 0.03 : 0.15);
    if (bar < 0.01) bar = 0.0;

    // Camera pan: compare this frame's column brightness with the last one.
    float cur[128];
    for (int i = 0; i < 128; i++) {
        float u = (float(i) + 0.5) / 128.0, s = 0.0;
        for (int r = 0; r < 8; r++)
            s += lnks_luma(LNKSB_tex(vec2(u, 0.2 + 0.6 * (float(r) + 0.5) / 8.0)).rgb);
        cur[i] = s / 8.0;
    }
    float best = 1e9, zero = 1e9; int best_s = 0;
    for (int sh = -12; sh <= 12; sh++) {
        float e = 0.0; int n = 0;
        for (int i = 16; i < 112; i++) {
            int j = i + sh;
            e += abs(cur[i] - prof[j]); n++;
        }
        e /= float(n);
        if (sh == 0) zero = e;
        if (e < best) { best = e; best_s = sh; }
    }
    // Only trust a pan that is clearly better than standing still.
    delta = (best < zero * 0.85) ? float(best_s) / 128.0 : 0.0;
    for (int i = 0; i < 128; i++) prof[i] = cur[i];
    imageStore(out_image, ivec2(0), vec4(bar, delta, 0.0, 1.0));
}

//!HOOK OUTPUT
//!BIND LNKSC
//!BIND LNKSSTATE
//!SAVE LNKST
//!WIDTH 128
//!HEIGHT 40
//!COMPUTE 16 8
//!DESC LNKS fill: smooth over time
void hook() {
    ivec2 id = ivec2(gl_GlobalInvocationID.xy);
    if (id.x >= 128 || id.y >= 40) return;
    vec2 p = (vec2(id) + 0.5) / vec2(128.0, 40.0);
    vec4 c = LNKSC_tex(p);
    int k = id.y * 128 + id.x;
    vec4 g = grid[k];
    // First frame jumps straight to the picture, then glow changes gently so the sides never flicker.
    g = vec4(mix(g.rgb, c.rgb, g.a < 0.5 ? 1.0 : 0.18), 1.0);
    grid[k] = g;
    imageStore(out_image, id, g);
}

//!HOOK OUTPUT
//!BIND LNKSB
//!BIND LNKSSTATE
//!SAVE LNKSM
//!WIDTH 256
//!HEIGHT 40
//!COMPUTE 16 8
//!DESC LNKS fill: scene memory
// Memory holds the world from 0.5 frame widths left of the picture to 0.5 right of it, in picture units.
void hook() {
    ivec2 id = ivec2(gl_GlobalInvocationID.xy);
    if (id.x >= 256 || id.y >= 40) return;
    float u = -0.5 + (float(id.x) + 0.5) / 128.0;
    float v = (float(id.y) + 0.5) / 40.0;
    vec4 m;
    if (u >= 0.0 && u <= 1.0) {
        m = vec4(LNKSB_tex(vec2(u, v)).rgb, 1.0);
    } else {
        // What was at u + delta last frame is at u now.
        float src = (u + delta + 0.5) * 128.0 - 0.5;
        int a = int(floor(src));
        float f = src - float(a);
        vec4 m0 = (a >= 0 && a < 256) ? mem[id.y * 256 + a] : vec4(0.0);
        vec4 m1 = (a + 1 >= 0 && a + 1 < 256) ? mem[id.y * 256 + a + 1] : vec4(0.0);
        m = mix(m0, m1, f);
        m.a *= 0.985;
    }
    imageStore(out_image, id, m);
}

//!HOOK OUTPUT
//!BIND LNKSM
//!BIND LNKSSTATE
//!SAVE LNKSN
//!WIDTH 1
//!HEIGHT 1
//!COMPUTE 16 8
//!DESC LNKS fill: keep memory
void hook() {
    // Copy the new memory back for the next frame (separate pass so no thread reads what another writes).
    for (int y = int(gl_LocalInvocationID.y); y < 40; y += 8)
        for (int x = int(gl_LocalInvocationID.x); x < 256; x += 16)
            mem[y * 256 + x] = LNKSM_tex((vec2(x, y) + 0.5) / vec2(256.0, 40.0));
    if (gl_LocalInvocationIndex == 0u)
        imageStore(out_image, ivec2(0), vec4(1.0));
}

//!HOOK OUTPUT
//!BIND HOOKED
//!BIND LNKST
//!BIND LNKSM
//!BIND LNKSS
//!BIND LNKSN
//!DESC LNKS picture
vec4 hook() {
    const int mode = LNKS_MODE;
    const float src_ar = 16.0 / 9.0;
    vec2 pos = HOOKED_pos;
    float out_ar = HOOKED_size.x / HOOKED_size.y;
    float bar = LNKSS_tex(vec2(0.5)).r;
    float content_ar = src_ar / (1.0 - 2.0 * bar);
    float k = out_ar / content_ar;
    float keep = LNKSN_tex(vec2(0.5)).r; // ties the memory copy pass into the graph
    if (k < 1.02 && bar < 0.001)
        return HOOKED_tex(pos);

    // How wide the game is on screen, and how much its centre is widened (a = 1.0 means untouched).
    float widen = mode == 2 ? 1.0 : 1.15;
    float a = mode == 2 ? 1.0 : 1.1;
    if (mode == 3) { widen = k; a = 1.3; }
    float wc = min(1.0, widen / k);
    float vsrc = bar + pos.y * (1.0 - 2.0 * bar);

    float dx = pos.x - 0.5;
    float t = dx / (0.5 * wc);
    float at = abs(t);
    vec3 game = vec3(0.0);
    if (at <= 1.0) {
        float f = a * t - (a - 1.0) * t * t * t;
        game = HOOKED_tex(vec2(0.5 + 0.5 * f, vsrc)).rgb;
        if (at < 0.97 || wc >= 0.999)
            return vec4(game, 1.0);
    }

    // Side fill. ue is where the picture would continue beyond its edge, in picture units.
    float side = sign(dx);
    float slope = (a - 3.0 * (a - 1.0)) / wc;          // picture units per screen unit at the edge
    float over = max(at - 1.0, 0.0) * 0.5 * wc;          // screen distance past the edge
    float span = max(0.5 - 0.5 * wc, 1e-4);
    float d = clamp(over / span, 0.0, 1.0);              // 0 at the picture edge, 1 at the screen edge
    float ue = side > 0.0 ? 1.0 + over * slope : -over * slope;

    // Glow: the edge mirrored inwards, soft and spread wider the further out it is.
    float um = side > 0.0 ? 1.0 - (ue - 1.0) * 0.6 : -ue * 0.6;
    um = clamp(um, 0.0, 1.0);
    float spread = 0.04 + 0.18 * d;
    vec3 glow = LNKST_tex(vec2(um, pos.y)).rgb * 0.5
              + LNKST_tex(vec2(um, clamp(pos.y - spread, 0.0, 1.0))).rgb * 0.25
              + LNKST_tex(vec2(um, clamp(pos.y + spread, 0.0, 1.0))).rgb * 0.25;

    if (mode == 1) {
        vec4 m = LNKSM_tex(vec2((ue + 0.5) * 0.5, vsrc));
        glow = mix(glow, m.rgb, clamp(m.a, 0.0, 1.0) * 0.85);
    }

    // Colour match: keep the hue, calm the saturation a little and fade gently towards the screen edge.
    float l = dot(glow, vec3(0.2126, 0.7152, 0.0722));
    glow = mix(vec3(l), glow, 0.85);
    glow *= mix(1.0, 0.62, pow(d, 1.4));
    float vy = abs(pos.y - 0.5) * 2.0;
    glow *= mix(1.0, 0.82, vy * vy * d);

    // Blend the last few percent of the picture into the glow so there is no seam.
    vec3 col = at <= 1.0 ? mix(game, glow, smoothstep(0.97, 1.0, at) * 0.45) : glow;
    float n = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    col += n / 255.0 + keep * 0.0;
    return vec4(col, 1.0);
}
