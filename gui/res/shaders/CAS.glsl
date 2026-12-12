// AMD FidelityFX Contrast Adaptive Sharpening (CAS) for libplacebo / mpv
// Tunable post-sharpening pass that enhances local detail while attenuating already-sharp edges.

//!HOOK OUTPUT
//!BIND HOOKED
//!DESC Contrast Adaptive Sharpening (CAS)

#ifndef CAS_SHARPNESS
#define CAS_SHARPNESS 0.30
#endif

vec4 hook() {
	// Fetch 3x3 neighborhood:
	// a b c
	// d e f
	// g h i
	vec3 a = HOOKED_texOff(vec2(-1.0, -1.0)).rgb;
	vec3 b = HOOKED_texOff(vec2( 0.0, -1.0)).rgb;
	vec3 c = HOOKED_texOff(vec2( 1.0, -1.0)).rgb;
	vec3 d = HOOKED_texOff(vec2(-1.0,  0.0)).rgb;
	vec4 center = HOOKED_tex(HOOKED_pos);
	vec3 e = center.rgb;
	vec3 f = HOOKED_texOff(vec2( 1.0,  0.0)).rgb;
	vec3 g = HOOKED_texOff(vec2(-1.0,  1.0)).rgb;
	vec3 h = HOOKED_texOff(vec2( 0.0,  1.0)).rgb;
	vec3 i = HOOKED_texOff(vec2( 1.0,  1.0)).rgb;

	// Soft min and max (blend of 5-tap cross and 9-tap box for smoother diagonals)
	vec3 mn = min(min(min(d, e), min(f, b)), h);
	vec3 mn2 = min(mn, min(min(a, c), min(g, i)));
	mn = (mn + mn2) * 0.5;

	vec3 mx = max(max(max(d, e), max(f, b)), h);
	vec3 mx2 = max(mx, max(max(a, c), max(g, i)));
	mx = (mx + mx2) * 0.5;

	// Smooth minimum distance to signal limit divided by peak (preserve HDR > 1.0 headroom)
	vec3 peak_limit = max(mx, vec3(1.0));
	vec3 rcp_mx = 1.0 / max(mx, vec3(1e-5));
	vec3 amp = sqrt(clamp(min(mn, max(peak_limit - mx, vec3(0.0))) * rcp_mx, 0.0, 1.0));

	// Filter shape controlled by CAS_SHARPNESS in [0, 1]
	float peak = -1.0 / mix(8.0, 5.0, clamp(float(CAS_SHARPNESS), 0.0, 1.0));
	vec3 w = amp * peak;

	// Per-channel reciprocal weight sum
	vec3 rcp_w = 1.0 / (1.0 + 4.0 * w);
	vec3 out_rgb = ((b + d + f + h) * w + e) * rcp_w;
	return vec4(clamp(out_rgb, vec3(0.0), peak_limit), center.a);
}
