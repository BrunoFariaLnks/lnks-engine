// LNKS Engine Looks: live colour grading for the stream. Brightness, contrast, colour strength, vibrance, shadows,
// warmth, red / green / blue and sharpness in one pass, right after the picture becomes RGB and before it is scaled,
// so every picture mode (Smart Fill included) is built from the graded picture.
// Every value is DYNAMIC: LNKS CONSOLE changes them live over the control pipe and nothing is recompiled.
// All values rest at 0.0, which leaves the picture exactly as the PS5 sent it.
// The sharpening step follows the contrast adaptive idea of AMD FidelityFX CAS (MIT licence).
// Licensed like the rest of LNKS Engine: GNU AGPL v3 with the OpenSSL exception.

//!PARAM lk_bright
//!DESC Brightness, lifts or lowers the mid tones and keeps black and white where they are
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_contrast
//!DESC Contrast, a soft S curve around mid grey
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_sat
//!DESC Colour strength
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_vib
//!DESC Vibrance, lifts the dull colours more than the strong ones
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_shadow
//!DESC Shadows, opens up or deepens the dark parts only
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_warm
//!DESC Warmth, towards orange or towards blue
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_r
//!DESC Red
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_g
//!DESC Green
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_b
//!DESC Blue
//!TYPE DYNAMIC float
//!MINIMUM -1.0
//!MAXIMUM 1.0
0.0

//!PARAM lk_sharp
//!DESC Sharpness
//!TYPE DYNAMIC float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.0

//!HOOK MAIN
//!BIND HOOKED
//!DESC LNKS look
float lk_luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec4 hook() {
    vec4 px = HOOKED_tex(HOOKED_pos);
    vec3 c = clamp(px.rgb, 0.0, 1.0);

    // Sharpness: each pixel is pushed away from its four neighbours, less where the picture is already
    // at full contrast, so edges get crisp without bright halos or boosted noise.
    if (lk_sharp > 0.001) {
        vec3 n = clamp(HOOKED_texOff(vec2(0.0, -1.0)).rgb, 0.0, 1.0);
        vec3 s = clamp(HOOKED_texOff(vec2(0.0, 1.0)).rgb, 0.0, 1.0);
        vec3 w = clamp(HOOKED_texOff(vec2(-1.0, 0.0)).rgb, 0.0, 1.0);
        vec3 e = clamp(HOOKED_texOff(vec2(1.0, 0.0)).rgb, 0.0, 1.0);
        vec3 mn = min(c, min(min(n, s), min(w, e)));
        vec3 mx = max(c, max(max(n, s), max(w, e)));
        vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1.0 / 255.0)), 0.0, 1.0));
        vec3 k = amp * (-lk_sharp / mix(8.0, 5.0, lk_sharp));
        c = clamp((c + (n + s + w + e) * k) / (1.0 + 4.0 * k), 0.0, 1.0);
    }

    // Red, green, blue and warmth are gains on the channels.
    vec3 gain = 1.0 + 0.30 * vec3(lk_r, lk_g, lk_b);
    gain *= 1.0 + lk_warm * vec3(0.10, 0.015, -0.12);
    c *= gain;

    // Brightness moves the mid tones along a gamma curve: black stays black, white stays white.
    c = pow(clamp(c, 0.0, 1.0), vec3(exp2(-0.72 * lk_bright)));

    // Shadows: only the dark parts move, the rest of the picture is left alone.
    float dark = 1.0 - smoothstep(0.0, 0.55, lk_luma(c));
    vec3 opened = pow(c, vec3(0.62));
    vec3 deepened = pow(c, vec3(1.55));
    c = mix(c, lk_shadow >= 0.0 ? opened : deepened, abs(lk_shadow) * dark);

    // Contrast: a soft S curve when raised (never clips), a gentle flattening when lowered.
    vec3 curve = c * c * (3.0 - 2.0 * c);
    vec3 flat_c = mix(vec3(0.5), c, 0.62);
    c = mix(c, lk_contrast >= 0.0 ? curve : flat_c, abs(lk_contrast));

    // Vibrance lifts dull colours the most; colour strength moves every colour the same way.
    float l = lk_luma(c);
    float chroma = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
    float amount = (1.0 + lk_sat) * (1.0 + lk_vib * (1.0 - chroma) * 0.9);
    c = mix(vec3(l), c, max(amount, 0.0));

    return vec4(clamp(c, 0.0, 1.0), px.a);
}
