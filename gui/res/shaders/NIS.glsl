// NVIDIA Image Scaling (NIS) inspired directional upscaler & adaptive sharpener for libplacebo / mpv
// Two-pass LUMA shader hook:
//   Pass 1 (NISTEX): 6-tap directional edge-adaptive scaling along dominant edge orientation
//   Pass 2 (LUMA):   Contrast-adaptive, overshoot-clamped sharpening

//!HOOK LUMA
//!BIND HOOKED
//!SAVE NISTEX
//!DESC NVIDIA Image Scaling (Directional Upscaler)
//!WHEN OUTPUT.w OUTPUT.h * LUMA.w LUMA.h * / 1.0 >
//!WIDTH OUTPUT.w OUTPUT.w LUMA.w 2 * < * LUMA.w 2 * OUTPUT.w LUMA.w 2 * > * + OUTPUT.w OUTPUT.w LUMA.w 2 * = * +
//!HEIGHT OUTPUT.h OUTPUT.h LUMA.h 2 * < * LUMA.h 2 * OUTPUT.h LUMA.h 2 * > * + OUTPUT.h OUTPUT.h LUMA.h 2 * = * +
//!COMPONENTS 1

float sampleLuma(vec2 pos) {
	return HOOKED_tex(pos).r;
}

float filterCubicWeight(float x) {
	// Catmull-Rom spline (B=0, C=0.5)
	float ax = abs(x);
	if (ax < 1.0)
		return (1.5 * ax - 2.5) * ax * ax + 1.0;
	if (ax < 2.0)
		return ((-0.5 * ax + 2.5) * ax - 4.0) * ax + 2.0;
	return 0.0;
}

float filterDirectionalWeight(float d) {
	// Compact cosine-windowed sinc approximation for 6-tap directional kernel
	float ad = min(abs(d), 2.0);
	float w = 1.0 - (ad * 0.5);
	float s = filterCubicWeight(ad);
	return s * (0.65 + 0.35 * w);
}

vec4 hook() {
	vec2 src_coord = HOOKED_pos * HOOKED_size - vec2(0.5);
	vec2 base = floor(src_coord);
	vec2 f = src_coord - base;
	vec2 origin = (base + vec2(0.5)) * HOOKED_pt;

	// Fetch 4x4 neighborhood around the target pixel
	float p[16];
	for (int j = 0; j < 4; ++j) {
		float dy = float(j - 1) * HOOKED_pt.y;
		for (int i = 0; i < 4; ++i) {
			float dx = float(i - 1) * HOOKED_pt.x;
			p[j * 4 + i] = sampleLuma(origin + vec2(dx, dy));
		}
	}

	// Standard 4x4 Catmull-Rom bicubic fallback
	vec4 wx = vec4(
		filterCubicWeight(-1.0 - f.x),
		filterCubicWeight( 0.0 - f.x),
		filterCubicWeight( 1.0 - f.x),
		filterCubicWeight( 2.0 - f.x)
	);
	vec4 wy = vec4(
		filterCubicWeight(-1.0 - f.y),
		filterCubicWeight( 0.0 - f.y),
		filterCubicWeight( 1.0 - f.y),
		filterCubicWeight( 2.0 - f.y)
	);

	float bicubic = 0.0;
	float wsum = 0.0;
	for (int j = 0; j < 4; ++j) {
		float row = p[j * 4 + 0] * wx.x + p[j * 4 + 1] * wx.y + p[j * 4 + 2] * wx.z + p[j * 4 + 3] * wx.w;
		bicubic += row * wy[j];
		wsum += wy[j] * (wx.x + wx.y + wx.z + wx.w);
	}
	bicubic /= max(wsum, 1e-5);

	// Local 2x2 bounding clamp to suppress ringing on sharp UI text
	float min2x2 = min(min(p[5], p[6]), min(p[9], p[10]));
	float max2x2 = max(max(p[5], p[6]), max(p[9], p[10]));

	// Edge orientation estimation on central 4x4 block (Sobel + diagonal gradients)
	float gx = (p[6] + p[10] - p[5] - p[9]) * 0.5
	         + (p[2] + p[14] - p[1] - p[13]) * 0.25;
	float gy = (p[9] + p[10] - p[5] - p[6]) * 0.5
	         + (p[8] + p[11] - p[4] - p[7]) * 0.25;

	float g_mag = sqrt(gx * gx + gy * gy);
	float edge_weight = clamp((g_mag - 0.025) * 8.0, 0.0, 1.0);

	float result = bicubic;
	if (edge_weight > 0.01) {
		// Edge tangent is perpendicular to gradient (-gy, gx)
		vec2 dir = normalize(vec2(-gy, gx));

		// 6-tap directional interpolation along the edge tangent
		float dir_sum = 0.0;
		float dir_wsum = 0.0;
		for (int k = -2; k <= 3; ++k) {
			float t = float(k) - dot(f, dir);
			float w = filterDirectionalWeight(t);
			vec2 sample_pos = HOOKED_pos + dir * (t * HOOKED_pt);
			dir_sum += sampleLuma(sample_pos) * w;
			dir_wsum += w;
		}
		float directional = dir_sum / max(dir_wsum, 1e-5);
		result = mix(bicubic, directional, edge_weight * 0.75);
	}

	result = clamp(result, min2x2 - 0.04, max2x2 + 0.04);
	return vec4(clamp(result, 0.0, 1.0), 0.0, 0.0, 1.0);
}

//!HOOK LUMA
//!BIND NISTEX
//!DESC NVIDIA Image Scaling (Adaptive Sharpening)
//!WHEN OUTPUT.w OUTPUT.h * LUMA.w LUMA.h * / 1.0 >
//!WIDTH NISTEX.w
//!HEIGHT NISTEX.h
//!COMPONENTS 1

#define NIS_SHARPNESS 0.72

vec4 hook() {
	float c = NISTEX_tex(NISTEX_pos).r;
	float n = NISTEX_texOff(vec2( 0.0, -1.0)).r;
	float s = NISTEX_texOff(vec2( 0.0,  1.0)).r;
	float w = NISTEX_texOff(vec2(-1.0,  0.0)).r;
	float e = NISTEX_texOff(vec2( 1.0,  0.0)).r;

	float nw = NISTEX_texOff(vec2(-1.0, -1.0)).r;
	float ne = NISTEX_texOff(vec2( 1.0, -1.0)).r;
	float sw = NISTEX_texOff(vec2(-1.0,  1.0)).r;
	float se = NISTEX_texOff(vec2( 1.0,  1.0)).r;

	float min_nb = min(min(min(n, s), min(w, e)), min(min(nw, ne), min(sw, se)));
	float max_nb = max(max(max(n, s), max(w, e)), max(max(nw, ne), max(sw, se)));
	float local_range = max_nb - min_nb;

	// High-pass detail weighted by edge contrast, suppressed in flat noisy areas
	float blur = (n + s + w + e) * 0.15 + (nw + ne + sw + se) * 0.10;
	float detail = c - blur;

	// Limit sharpening on extreme high-contrast edges and noisy flat blocks
	float contrast_gate = clamp((local_range - 0.015) * 10.0, 0.0, 1.0)
	                    * (1.0 - clamp((local_range - 0.35) * 1.5, 0.0, 0.5));
	float max_boost = local_range * 0.35;
	float sharpened = c + clamp(detail * NIS_SHARPNESS * contrast_gate, -max_boost, max_boost);

	return vec4(clamp(sharpened, 0.0, 1.0), 0.0, 0.0, 1.0);
}
