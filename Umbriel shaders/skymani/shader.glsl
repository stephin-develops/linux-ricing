// Santa Sleigh Magic: a glowing sleigh with Santa and three trotting reindeer flies
// left to right across the window. It cuts the content with an aurora-coloured
// edge, leaves a rainbow ribbon of light and a shower of twinkling coloured snow
// and stars in its wake, and bobs with a soft magical aura.
//
//   Close: the sleigh sweeps the content away.
//   Open:  the sleigh sweeps and the content is revealed behind it.
//
// Both directions share the same sweep, so close then open feels continuous.
// Uses umbriel_clamped_progress and umbriel_direction. No umbriel_time, no palette.

// ---- Tuning (logical pixels) ---------------------------------------------
const float EDGE_SOFT    = 3.0;
const float EDGE_WAVE    = 14.0;   // gentle wave in the cut edge
const float EDGE_FREQ    = 0.03;
const float FROST_WIDTH  = 22.0;   // how far the aurora frost spreads from the cut
const float FROST_GAIN   = 0.45;
const float RIM_GAIN     = 0.9;
const float RIBBON_GAIN  = 0.85;   // rainbow ribbon brightness
const float RIBBON_LEN   = 180.0;  // how far the ribbon trails behind the sleigh
const float FLAKE_CELL   = 14.0;
const float FLAKE_GAIN   = 1.0;
const float BOB_AMP      = 5.0;
const float MARGIN       = 220.0;  // sleigh starts and ends fully off the window
const float AURA_SIZE    = 65.0;
// ---------------------------------------------------------------------------

const float PI = 3.14159265;
const float TAU = 6.28318531;

const vec3 SANTA_RED = vec3(0.86, 0.10, 0.16);
const vec3 GOLD      = vec3(1.00, 0.84, 0.38);
const vec3 FUR       = vec3(0.98, 0.98, 1.00);
const vec3 SKIN      = vec3(0.98, 0.82, 0.68);
const vec3 BROWN     = vec3(0.62, 0.38, 0.20);
const vec3 ANTLER    = vec3(0.36, 0.22, 0.10);
const vec3 NOSE      = vec3(1.00, 0.25, 0.30);
const vec3 SNOW      = vec3(0.98, 0.99, 1.00);

// Smooth rainbow / aurora palette.
vec3 pal(float t) {
    return 0.5 + 0.5 * cos(TAU * (t + vec3(0.0, 0.33, 0.67)));
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float sd_box(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float sd_seg(vec2 p, vec2 a, vec2 b, float r) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h) - r;
}

float sd_ell(vec2 p, vec2 r) {
    return (length(p / r) - 1.0) * min(r.x, r.y);
}

void paint(inout vec3 c, inout float a, float sd, vec3 col) {
    float m = 1.0 - smoothstep(-0.6, 0.6, sd);
    c = mix(c, col, m);
    a = max(a, m);
}

vec4 animation(vec2 uv) {
    float w = umbriel_clamped_progress;
    bool opening = umbriel_direction > 0.0;

    if (opening ? w >= 1.0 : w <= 0.0) { return umbriel_sample(uv); }
    if (opening ? w <= 0.0 : w >= 1.0) { return vec4(0.0); }

    vec2 p = uv * umbriel_size - 0.5 * umbriel_size;
    float half_w = 0.5 * umbriel_size.x;

    float f = mix(-half_w - MARGIN, half_w + MARGIN, w);

    // Kept side and the wavy cut edge.
    float edge = EDGE_WAVE * sin(p.y * EDGE_FREQ + w * 4.0);
    float d = (opening ? (f - p.x) : (p.x - f)) - edge;

    // ---- Window content with aurora frost and a glowing edge --------------
    vec4 base = umbriel_sample(uv);
    float m = smoothstep(0.0, EDGE_SOFT, d);
    vec3 rgb = base.rgb * m;
    float a = base.a * m;

    vec3 aurora = pal(p.y * 0.004 + w * 1.5);
    float frost = d > 0.0 ? exp(-d / FROST_WIDTH) * FROST_GAIN : 0.0;
    rgb = mix(rgb, aurora * a, frost);

    vec3 rim_col = pal(p.x * 0.005 + w * 3.0);
    float rim = exp(-abs(d) / 3.0) * RIM_GAIN;
    rgb = rim_col * rim + rgb * (1.0 - rim);
    a = rim + a * (1.0 - rim);

    // ---- Rainbow ribbon of light trailing behind the sleigh ---------------
    float tb = max(f - p.x, 0.0);                  // distance behind the sleigh
    float fade = exp(-tb / RIBBON_LEN) * step(0.0, f - p.x);
    for (int k = 0; k < 3; k++) {
        float kf = float(k);
        float wave = 38.0 * sin(tb * 0.028 - w * 9.0 + kf * 1.1)
                   + 18.0 * sin(tb * 0.06 + w * 6.0 + kf);
        float yc = wave * (0.6 + 0.2 * kf) + (kf - 1.0) * 16.0;
        float band = exp(-abs(p.y - yc) / 2.6) * fade * RIBBON_GAIN;
        vec3 rc = pal(tb * 0.004 + kf * 0.33 + w * 2.0);
        rgb += rc * band;
        a = a + band * (1.0 - a);
    }

    // ---- Coloured twinkling snow and stars --------------------------------
    vec2 pf = vec2(p.x + 8.0 * sin(p.y * 0.05 + w * 3.0), p.y + w * 220.0);
    vec2 cid = floor(pf / FLAKE_CELL);
    float hh = hash21(cid);
    vec2 sp = (cid + 0.5 + 0.3 * (vec2(hh, fract(hh * 13.7)) - 0.5)) * FLAKE_CELL;
    vec2 l = pf - sp;
    float size = mix(0.9, 2.4, fract(hh * 7.3));
    float flake = step(0.45, hh) * (1.0 - smoothstep(size - 0.6, size + 0.4, length(l)));
    float tw = 0.6 + 0.4 * sin(w * 40.0 + hh * 60.0);
    float trail = smoothstep(f - 280.0, f - 20.0, p.x) * (1.0 - smoothstep(f - 6.0, f + 30.0, p.x));

    // Four-point stars on a subset of cells, pulsing gold.
    float is_star = step(0.9, fract(hh * 91.7));
    float star = (exp(-abs(l.x) * 0.7) * exp(-l.y * l.y * 0.3)
                + exp(-abs(l.y) * 0.7) * exp(-l.x * l.x * 0.3)) * 0.7 * is_star;
    float pulse = 0.5 + 0.5 * sin(w * 25.0 + hh * 40.0);

    vec3 flake_col = mix(pal(hh + w * 0.7), SNOW, 0.35);
    vec3 star_col = GOLD * (0.7 + 0.3 * pulse);
    float sn = (flake * tw * FLAKE_GAIN + star * pulse) * trail;
    vec3 snow_col = mix(flake_col, star_col, clamp(is_star, 0.0, 1.0));
    rgb = snow_col * sn + rgb * (1.0 - sn);
    a = sn + a * (1.0 - sn);

    // ---- Sleigh, Santa and reindeer ---------------------------------------
    float bob = BOB_AMP * sin(w * 14.0);
    // Screen y grows downward, so negate y to keep the sleigh upright.
    vec2 q = vec2(p.x - f, -p.y - bob);

    // Soft magical aura around the sleigh.
    float aura = exp(-length(q - vec2(-5.0, 4.0)) / AURA_SIZE) * 0.55;
    vec3 aura_col = pal(w * 2.0 + 0.2);
    rgb += aura_col * aura * (1.0 - a * 0.5);
    a = a + aura * (1.0 - a) * 0.6;

    vec3 sc = vec3(0.0);
    float sa = 0.0;

    // Shimmering reins sparkling back to the first reindeer.
    paint(sc, sa, sd_seg(q, vec2(24.0, -4.0), vec2(45.0, -4.0), 1.0),
          pal(w * 3.0 + 0.5));

    // Three reindeer leading the sleigh, trotting and jingling bells.
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float x0 = 60.0 + fi * 28.0;
        float phase = w * 30.0 + fi * 1.7;
        float leg = 2.5 * sin(phase);
        float hop = 1.5 * abs(sin(phase * 0.5));
        vec2 off = vec2(0.0, hop);

        paint(sc, sa, sd_seg(q, vec2(x0 - 7.0, -9.0) + off, vec2(x0 - 9.0 + leg, -22.0) + off, 1.7), BROWN);
        paint(sc, sa, sd_seg(q, vec2(x0 + 6.0, -9.0) + off, vec2(x0 + 8.0 - leg, -22.0) + off, 1.7), BROWN);
        paint(sc, sa, sd_ell(q - vec2(x0, -4.0) - off, vec2(13.0, 7.5)), BROWN);
        paint(sc, sa, sd_seg(q, vec2(x0 + 9.0, -2.0) + off, vec2(x0 + 15.0, 6.0) + off, 3.6), BROWN);
        paint(sc, sa, length(q - vec2(x0 + 17.0, 8.0) - off) - 5.5, BROWN);
        paint(sc, sa, length(q - vec2(x0 + 22.0, 6.0) - off) - 2.3, NOSE);
        paint(sc, sa, sd_seg(q, vec2(x0 + 15.0, 13.0) + off, vec2(x0 + 10.0, 24.0) + off, 1.3), ANTLER);
        paint(sc, sa, sd_seg(q, vec2(x0 + 18.0, 13.0) + off, vec2(x0 + 24.0, 23.0) + off, 1.3), ANTLER);

        // Jingling bell under the neck.
        float jingle = 1.2 * sin(phase * 1.3);
        paint(sc, sa, length(q - vec2(x0 + 11.0 + jingle, -7.0)) - 2.0, GOLD);
    }

    // Rainbow runners that shimmer as they move.
    paint(sc, sa, sd_seg(q, vec2(-50.0, -24.0), vec2(32.0, -24.0), 2.6),
          pal(q.x * 0.008 + w * 3.0));
    paint(sc, sa, sd_seg(q, vec2(-50.0, -24.0), vec2(-58.0, -14.0), 2.6),
          pal(q.x * 0.008 + w * 3.0 + 0.3));

    // Sleigh body in festive red, with a shimmering colour trim.
    vec3 trim = pal(w * 2.0 + 0.3);
    paint(sc, sa, sd_box(q - vec2(-10.0, 0.0), vec2(34.0, 14.0), 6.0), SANTA_RED);
    paint(sc, sa, sd_box(q - vec2(-10.0, 13.0), vec2(34.0, 2.2), 1.0), GOLD);
    paint(sc, sa, sd_box(q - vec2(-10.0, 16.5), vec2(34.0, 1.6), 1.0), trim);

    // Presents in colours that cycle, with gold ribbons.
    paint(sc, sa, sd_box(q - vec2(-22.0, 12.0), vec2(8.0, 7.0), 1.0), pal(0.30 + w));
    paint(sc, sa, sd_box(q - vec2(-22.0, 12.0), vec2(8.0, 1.0), 0.5), GOLD);
    paint(sc, sa, sd_box(q - vec2(-10.0, 13.0), vec2(6.0, 6.0), 1.0), pal(0.60 + w));
    paint(sc, sa, sd_box(q - vec2(0.0, 12.0), vec2(7.0, 6.5), 1.0), pal(0.90 + w));

    // Santa: fluffy beard, rosy face, sparkly red hat, waving arm.
    paint(sc, sa, length(q - vec2(-4.0, 19.0)) - 7.8, FUR);
    paint(sc, sa, length(q - vec2(-4.0, 26.0)) - 7.5, SKIN);
    paint(sc, sa, length(q - vec2(-2.0, 24.0)) - 1.0, NOSE * 0.7);
    float wave_arm = 4.0 * sin(w * 16.0);
    paint(sc, sa, sd_seg(q, vec2(-6.0, 15.0), vec2(-16.0 + wave_arm, 24.0), 2.6), SKIN);
    paint(sc, sa, sd_seg(q, vec2(-14.0, 31.0), vec2(4.0, 44.0), 6.0), SANTA_RED);
    paint(sc, sa, sd_seg(q, vec2(-15.0, 31.0), vec2(6.0, 31.0), 2.4), FUR);
    paint(sc, sa, length(q - vec2(4.0, 44.0)) - 3.4, pal(w * 4.0));

    rgb = sc * sa + rgb * (1.0 - sa);
    a = sa + a * (1.0 - sa);

    return vec4(rgb, a);
}
