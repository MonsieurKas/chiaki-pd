// SSimDownscaler: Perceptual Structural-Similarity variance-preserving downscaler hook
// Restores local micro-contrast lost during downsampling (e.g. 2x FSRCNNX / 4K supersampling -> 1440p)
// while clamping strictly to local neighborhood bounds to prevent ringing.

//!HOOK POSTKERNEL
//!BIND HOOKED
//!BIND PREKERNEL
//!DESC SSimDownscaler (Perceptual Variance-Preserving Downscale)
//!WHEN OUTPUT.w PREKERNEL.w < OUTPUT.h PREKERNEL.h < +

vec4 hook() {
	vec4 center = HOOKED_tex(HOOKED_pos);

	// Compute 3x3 post-downscale mean and variance around the output pixel
	vec3 sum_l = vec3(0.0);
	vec3 sum_l2 = vec3(0.0);
	vec3 local_min = center.rgb;
	vec3 local_max = center.rgb;

	for (int j = -1; j <= 1; ++j) {
		for (int i = -1; i <= 1; ++i) {
			vec3 s = HOOKED_texOff(vec2(float(i), float(j))).rgb;
			sum_l += s;
			sum_l2 += s * s;
			local_min = min(local_min, s);
			local_max = max(local_max, s);
		}
	}

	vec3 mean_l = sum_l * (1.0 / 9.0);
	vec3 var_l = max(sum_l2 * (1.0 / 9.0) - mean_l * mean_l, vec3(0.0));

	// Estimate source (pre-kernel) local variance over the footprint corresponding to 3x3 output pixels
	vec2 scale_ratio = max(PREKERNEL_size / HOOKED_size, vec2(1.0));
	vec2 pre_step = scale_ratio * PREKERNEL_pt * 0.5;
	vec3 sum_h = vec3(0.0);
	vec3 sum_h2 = vec3(0.0);
	for (int j = -1; j <= 1; ++j) {
		for (int i = -1; i <= 1; ++i) {
			vec3 s = PREKERNEL_tex(HOOKED_pos + vec2(float(i), float(j)) * pre_step).rgb;
			sum_h += s;
			sum_h2 += s * s;
		}
	}
	vec3 mean_h = sum_h * (1.0 / 9.0);
	vec3 var_h = max(sum_h2 * (1.0 / 9.0) - mean_h * mean_h, vec3(0.0));

	// Bounded SSIM variance restoration factor (prevents amplifying flat compression noise)
	const vec3 c_stab = vec3(1e-4);
	vec3 gain = clamp(sqrt((var_h + c_stab) / (var_l + c_stab)), vec3(1.0), vec3(1.35));

	vec3 restored = mean_l + gain * (center.rgb - mean_l);
	// Soft neighborhood clamp (allows subtle micro-contrast lift without ringing)
	vec3 margin = 0.04 * (local_max - local_min);
	vec3 final_rgb = clamp(restored, local_min - margin, local_max + margin);
	// Preserve linear HDR highlights (> 1.0 / 203 nits) before libplacebo tone-mapping,
	// while keeping SDR [0, 1] upper clamping identical.
	return vec4(clamp(final_rgb, vec3(0.0), max(local_max, vec3(1.0))), center.a);
}
