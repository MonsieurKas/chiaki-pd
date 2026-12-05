// Chroma-from-Luma (CfL) Linear Prediction for 4:2:0 -> 4:4:4 chroma upscaling
// Uses local luma-chroma linear regression with 2x2 chroma bounding clamp to prevent ringing/bleeding.

//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!DESC Chroma-from-Luma Prediction (4:2:0 -> 4:4:4)
//!WHEN CHROMA.w LUMA.w <
//!WIDTH LUMA.w
//!HEIGHT LUMA.h
//!OFFSET ALIGN

vec4 hook() {
	float luma_center = LUMA_tex(LUMA_pos).x;

	// Chroma grid coordinates (4x4 neighborhood centered around current position)
	vec2 chroma_coord = HOOKED_pos * HOOKED_size - vec2(0.5);
	vec2 base = floor(chroma_coord);
	vec2 f = chroma_coord - base;
	vec2 origin = (base + vec2(0.5)) * HOOKED_pt;

	// Offset from chroma texel center to 2x2 co-sited luma texel neighborhood
	vec2 luma_half = 0.5 * LUMA_pt;

	float sum_l = 0.0;
	float sum_ll = 0.0;
	vec2 sum_c = vec2(0.0);
	vec2 sum_lc = vec2(0.0);

	// Track 2x2 bounding box around center for ringing-free clamp
	vec2 c_min = vec2(1e6);
	vec2 c_max = vec2(-1e6);

	for (int j = 0; j < 4; ++j) {
		float dy = float(j - 1) * HOOKED_pt.y;
		for (int i = 0; i < 4; ++i) {
			float dx = float(i - 1) * HOOKED_pt.x;
			vec2 c_pos = origin + vec2(dx, dy);
			vec2 c = HOOKED_tex(c_pos).xy;

			// Box-average the 2x2 luma block corresponding to this 4:2:0 chroma sample
			float l00 = LUMA_tex(c_pos + vec2(-luma_half.x, -luma_half.y)).x;
			float l10 = LUMA_tex(c_pos + vec2( luma_half.x, -luma_half.y)).x;
			float l01 = LUMA_tex(c_pos + vec2(-luma_half.x,  luma_half.y)).x;
			float l11 = LUMA_tex(c_pos + vec2( luma_half.x,  luma_half.y)).x;
			float l = 0.25 * (l00 + l10 + l01 + l11);

			sum_l += l;
			sum_ll += l * l;
			sum_c += c;
			sum_lc += l * c;

			if (i >= 1 && i <= 2 && j >= 1 && j <= 2) {
				c_min = min(c_min, c);
				c_max = max(c_max, c);
			}
		}
	}

	const float inv_n = 1.0 / 16.0;
	float mean_l = sum_l * inv_n;
	vec2 mean_c = sum_c * inv_n;
	float var_l = max(sum_ll * inv_n - mean_l * mean_l, 0.0);
	vec2 cov_lc = sum_lc * inv_n - mean_l * mean_c;

	// Regularized linear regression slope: c = mean_c + alpha * (luma_center - mean_l)
	const float eps = 1e-4;
	vec2 alpha = clamp(cov_lc / (var_l + eps), vec2(-1.5), vec2(1.5));
	vec2 cfl_pred = mean_c + alpha * (luma_center - mean_l);

	// Smoothly blend with bilinear chroma in flat luma regions where regression has low confidence
	vec2 c_bilinear = HOOKED_tex(HOOKED_pos).xy;
	float confidence = smoothstep(0.0002, 0.0025, var_l);
	vec2 blended = mix(c_bilinear, cfl_pred, confidence);

	// Clamp to local 2x2 chroma bounds to avoid color overshoot/bleeding
	vec2 final_uv = clamp(blended, c_min, c_max);
	return vec4(final_uv, 0.0, 1.0);
}
