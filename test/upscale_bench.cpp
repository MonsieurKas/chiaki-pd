#include <QCoreApplication>
#include <QFile>
#include <QLoggingCategory>
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <vector>

extern "C" {
#define PL_LIBAV_IMPLEMENTATION 0
#include <libavutil/frame.h>
#include <libavutil/hwcontext.h>
#include <libplacebo/gpu.h>
#include <libplacebo/log.h>
#include <libplacebo/renderer.h>
#include <libplacebo/shaders/custom.h>
#include <libplacebo/utils/libav.h>
#include <libplacebo/vulkan.h>
}

#ifdef Q_OS_WIN
#include <libavutil/hwcontext_d3d11va.h>
#include <vulkan/vulkan.h>
#include <vulkan/vulkan_win32.h>
#include "d3d11vkinterop.h"
#include "rtxvsrprocessor.h"
#endif

Q_LOGGING_CATEGORY(chiakiGui, "chiaki.gui")

static const struct pl_hook *loadHookFromResource(pl_gpu gpu, const char *res_path)
{
	QFile f(QString::fromUtf8(res_path));
	if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
		std::fprintf(stderr, "FAIL: could not open shader resource %s\n", res_path);
		return nullptr;
	}
	QByteArray data = f.readAll();
	const struct pl_hook *hook = pl_mpv_user_shader_parse(gpu, data.constData(), static_cast<size_t>(data.size()));
	if (!hook) {
		std::fprintf(stderr, "FAIL: pl_mpv_user_shader_parse failed for %s\n", res_path);
		return nullptr;
	}
	return hook;
}

static AVFrame *createSyntheticSwFrame(int w, int h, AVPixelFormat pix_fmt, bool hdr10)
{
	AVFrame *frame = av_frame_alloc();
	if (!frame)
		return nullptr;
	frame->format = pix_fmt;
	frame->width = w;
	frame->height = h;
	frame->colorspace = hdr10 ? AVCOL_SPC_BT2020_NCL : AVCOL_SPC_BT709;
	frame->color_range = AVCOL_RANGE_MPEG;
	frame->color_primaries = hdr10 ? AVCOL_PRI_BT2020 : AVCOL_PRI_BT709;
	frame->color_trc = hdr10 ? AVCOL_TRC_SMPTE2084 : AVCOL_TRC_BT709;
	frame->chroma_location = AVCHROMA_LOC_LEFT;
	if (av_frame_get_buffer(frame, 32) < 0) {
		av_frame_free(&frame);
		return nullptr;
	}
	if (pix_fmt == AV_PIX_FMT_P010LE) {
		for (int y = 0; y < h; ++y) {
			uint16_t *row = reinterpret_cast<uint16_t *>(frame->data[0] + y * frame->linesize[0]);
			for (int x = 0; x < w; ++x)
				row[x] = static_cast<uint16_t>((((x ^ y) & 0xFF) + 256) << 6);
		}
		for (int y = 0; y < h / 2; ++y) {
			uint16_t *uv = reinterpret_cast<uint16_t *>(frame->data[1] + y * frame->linesize[1]);
			for (int x = 0; x < w / 2; ++x) {
				uv[2 * x + 0] = static_cast<uint16_t>(360 << 6);
				uv[2 * x + 1] = static_cast<uint16_t>(860 << 6);
			}
		}
	} else {
		for (int y = 0; y < h; ++y) {
			uint8_t *row = frame->data[0] + y * frame->linesize[0];
			for (int x = 0; x < w; ++x)
				row[x] = static_cast<uint8_t>(((x ^ y) & 0x3F) + 72);
		}
		for (int y = 0; y < h / 2; ++y) {
			uint8_t *uv = frame->data[1] + y * frame->linesize[1];
			for (int x = 0; x < w / 2; ++x) {
				uv[2 * x + 0] = 90;
				uv[2 * x + 1] = 235;
			}
		}
	}
	return frame;
}

static bool benchPlaceboHooks(pl_gpu gpu,
                              pl_renderer renderer,
                              const struct pl_frame *src,
                              struct pl_frame *dst,
                              const struct pl_hook *const *hooks,
                              int num_hooks,
                              const char *label,
                              int frames)
{
	struct pl_render_params params = pl_render_high_quality_params;
	if (hooks && num_hooks > 0) {
		params.hooks = hooks;
		params.num_hooks = num_hooks;
	}

	// Warmup frame (compiles shader pipelines)
	if (!pl_render_image(renderer, src, dst, &params)) {
		std::fprintf(stderr, "FAIL: warmup pl_render_image failed for %s\n", label);
		return false;
	}
	pl_gpu_finish(gpu);

	auto t0 = std::chrono::steady_clock::now();
	for (int i = 0; i < frames; ++i) {
		if (!pl_render_image(renderer, src, dst, &params)) {
			std::fprintf(stderr, "FAIL: pl_render_image failed at frame %d for %s\n", i, label);
			return false;
		}
		pl_gpu_finish(gpu);
	}
	auto t1 = std::chrono::steady_clock::now();
	double total_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
	std::printf("  %-34s %7.3f ms/frame  (%d frames, %dx%d -> %dx%d)\n",
	            label, total_ms / frames, frames,
	            static_cast<int>(src->crop.x1), static_cast<int>(src->crop.y1),
	            static_cast<int>(dst->crop.x1), static_cast<int>(dst->crop.y1));
	return true;
}

static struct pl_frame makeRenderTargetFrame(pl_tex tex, int w, int h)
{
	struct pl_frame f = {};
	f.num_planes = 1;
	f.planes[0].texture = tex;
	f.planes[0].components = 4;
	f.planes[0].component_mapping[0] = 0;
	f.planes[0].component_mapping[1] = 1;
	f.planes[0].component_mapping[2] = 2;
	f.planes[0].component_mapping[3] = 3;
	f.crop = { 0.0f, 0.0f, static_cast<float>(w), static_cast<float>(h) };
	f.repr = pl_color_repr_rgb;
	f.repr.alpha = PL_ALPHA_NONE;
	f.color = pl_color_space_srgb;
	return f;
}

static bool verifyRenderedRedPattern(pl_gpu gpu, pl_tex tex, double *out_r, double *out_g, double *out_b)
{
	std::vector<uint8_t> patch(64 * 64 * 4, 0);
	struct pl_tex_transfer_params dl = {};
	dl.tex = tex;
	dl.rc = { 0, 0, 0, 64, 64, 1 };
	dl.ptr = patch.data();
	if (!pl_tex_download(gpu, &dl))
		return false;
	const bool non_uniform = std::any_of(patch.begin(), patch.end(), [](uint8_t b) { return b != 0 && b != 255; });
	double sum_r = 0.0, sum_g = 0.0, sum_b = 0.0;
	constexpr size_t n_px = 64 * 64;
	for (size_t i = 0; i < n_px; ++i) {
		sum_r += patch[i * 4 + 0];
		sum_g += patch[i * 4 + 1];
		sum_b += patch[i * 4 + 2];
	}
	const double mean_r = sum_r / static_cast<double>(n_px);
	const double mean_g = sum_g / static_cast<double>(n_px);
	const double mean_b = sum_b / static_cast<double>(n_px);
	if (out_r) *out_r = mean_r;
	if (out_g) *out_g = mean_g;
	if (out_b) *out_b = mean_b;
	return non_uniform && (mean_r > mean_b + 60.0) && (mean_r > mean_g + 30.0);
}

#ifdef Q_OS_WIN
static AVFrame *createD3D11GpuFrame(int w, int h, AVPixelFormat sw_fmt, bool hdr10,
                                    const uint8_t *target_luid, AVBufferRef **out_dev_ref, AVBufferRef **out_frames_ref)
{
	char adapter_str[16] = {};
	const char *device_arg = nullptr;
	if (target_luid) {
		IDXGIFactory1 *factory = nullptr;
		if (SUCCEEDED(CreateDXGIFactory1(IID_IDXGIFactory1, reinterpret_cast<void **>(&factory))) && factory) {
			for (UINT i = 0;; ++i) {
				IDXGIAdapter1 *adapter = nullptr;
				if (factory->EnumAdapters1(i, &adapter) == DXGI_ERROR_NOT_FOUND)
					break;
				DXGI_ADAPTER_DESC1 desc = {};
				if (SUCCEEDED(adapter->GetDesc1(&desc)) &&
				    std::memcmp(&desc.AdapterLuid, target_luid, 8) == 0) {
					std::snprintf(adapter_str, sizeof(adapter_str), "%u", i);
					device_arg = adapter_str;
					adapter->Release();
					break;
				}
				adapter->Release();
			}
			factory->Release();
		}
	}

	AVBufferRef *hw_dev = nullptr;
	if (av_hwdevice_ctx_create(&hw_dev, AV_HWDEVICE_TYPE_D3D11VA, device_arg, nullptr, 0) < 0 || !hw_dev)
		return nullptr;

	AVBufferRef *hw_frames = av_hwframe_ctx_alloc(hw_dev);
	if (!hw_frames) {
		av_buffer_unref(&hw_dev);
		return nullptr;
	}
	auto *fc = reinterpret_cast<AVHWFramesContext *>(hw_frames->data);
	fc->format = AV_PIX_FMT_D3D11;
	fc->sw_format = sw_fmt;
	fc->width = w;
	fc->height = h;
	fc->initial_pool_size = 4;
	auto *d3d_fc = reinterpret_cast<AVD3D11VAFramesContext *>(fc->hwctx);
	d3d_fc->BindFlags = D3D11_BIND_DECODER;
	if (av_hwframe_ctx_init(hw_frames) < 0) {
		av_buffer_unref(&hw_frames);
		av_buffer_unref(&hw_dev);
		return nullptr;
	}

	AVFrame *sw = createSyntheticSwFrame(w, h, sw_fmt, hdr10);
	AVFrame *hw = av_frame_alloc();
	if (!sw || !hw || av_hwframe_get_buffer(hw_frames, hw, 0) < 0 || av_hwframe_transfer_data(hw, sw, 0) < 0) {
		av_frame_free(&sw);
		av_frame_free(&hw);
		av_buffer_unref(&hw_frames);
		av_buffer_unref(&hw_dev);
		return nullptr;
	}
	av_frame_copy_props(hw, sw);
	hw->colorspace = sw->colorspace;
	hw->color_range = sw->color_range;
	hw->color_primaries = sw->color_primaries;
	hw->color_trc = sw->color_trc;
	hw->chroma_location = sw->chroma_location;
	av_frame_free(&sw);

	*out_dev_ref = hw_dev;
	*out_frames_ref = hw_frames;
	return hw;
}
#endif

int main(int argc, char **argv)
{
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	std::setvbuf(stderr, nullptr, _IONBF, 0);
	QCoreApplication app(argc, argv);

	struct pl_log_params log_params = {};
	log_params.log_cb = pl_log_color;
	log_params.log_level = PL_LOG_WARN;
	pl_log log = pl_log_create(PL_API_VER, &log_params);

	struct pl_vk_inst_params inst_params = pl_vk_inst_default_params;
	pl_vk_inst vk_inst = pl_vk_inst_create(log, &inst_params);
	if (!vk_inst) {
		std::fprintf(stderr, "FAIL: pl_vk_inst_create failed\n");
		pl_log_destroy(&log);
		return 1;
	}

	const char *opt_dev_extensions[] = {
#ifdef Q_OS_WIN
		VK_KHR_EXTERNAL_MEMORY_EXTENSION_NAME,
		VK_KHR_EXTERNAL_MEMORY_WIN32_EXTENSION_NAME,
#else
		nullptr
#endif
	};

	struct pl_vulkan_params vk_params = pl_vulkan_default_params;
	vk_params.instance = vk_inst->instance;
	vk_params.get_proc_addr = vk_inst->get_proc_addr;
	vk_params.allow_software = false;
#ifdef Q_OS_WIN
	vk_params.opt_extensions = opt_dev_extensions;
	vk_params.num_opt_extensions = static_cast<int>(sizeof(opt_dev_extensions) / sizeof(opt_dev_extensions[0]));
#endif
	pl_vulkan vk = pl_vulkan_create(log, &vk_params);
	if (!vk) {
		std::fprintf(stderr, "FAIL: pl_vulkan_create failed\n");
		pl_vk_inst_destroy(&vk_inst);
		pl_log_destroy(&log);
		return 1;
	}

	pl_gpu gpu = vk->gpu;
	const struct pl_hook *fsr_hook = loadHookFromResource(gpu, ":/shaders/FSR.glsl");
	const struct pl_hook *nis_hook = loadHookFromResource(gpu, ":/shaders/NIS.glsl");
	const struct pl_hook *fsrcnnx8_hook = loadHookFromResource(gpu, ":/shaders/FSRCNNX_x2_8-0-4-1.glsl");
	const struct pl_hook *fsrcnnx16_hook = loadHookFromResource(gpu, ":/shaders/FSRCNNX_x2_16-0-4-1.glsl");
	const struct pl_hook *cfl_hook = loadHookFromResource(gpu, ":/shaders/CfL_Prediction.glsl");
	const struct pl_hook *ssim_hook = loadHookFromResource(gpu, ":/shaders/SSimDownscaler.glsl");
	const struct pl_hook *cas_hook = loadHookFromResource(gpu, ":/shaders/CAS.glsl");
	if (!fsr_hook || !nis_hook || !fsrcnnx8_hook || !fsrcnnx16_hook || !cfl_hook || !ssim_hook || !cas_hook) {
		pl_mpv_user_shader_destroy(&fsr_hook);
		pl_mpv_user_shader_destroy(&nis_hook);
		pl_mpv_user_shader_destroy(&fsrcnnx8_hook);
		pl_mpv_user_shader_destroy(&fsrcnnx16_hook);
		pl_mpv_user_shader_destroy(&cfl_hook);
		pl_mpv_user_shader_destroy(&ssim_hook);
		pl_mpv_user_shader_destroy(&cas_hook);
		pl_vulkan_destroy(&vk);
		pl_vk_inst_destroy(&vk_inst);
		pl_log_destroy(&log);
		return 1;
	}

	pl_fmt rgba_fmt = pl_find_named_fmt(gpu, "rgba8");
	struct pl_tex_params dst_tex_params = {};
	dst_tex_params.w = 2560;
	dst_tex_params.h = 1440;
	dst_tex_params.format = rgba_fmt;
	dst_tex_params.renderable = true;
	dst_tex_params.storable = true;
	dst_tex_params.host_readable = true;
	pl_tex dst_tex = pl_tex_create(gpu, &dst_tex_params);

	struct pl_tex_params ss_tex_params = dst_tex_params;
	ss_tex_params.w = 3840;
	ss_tex_params.h = 2160;
	ss_tex_params.sampleable = true;
	ss_tex_params.host_readable = false;
	pl_tex ss_tex = pl_tex_create(gpu, &ss_tex_params);

	AVFrame *av_src_720 = createSyntheticSwFrame(1280, 720, AV_PIX_FMT_NV12, false);
	AVFrame *av_src_1080 = createSyntheticSwFrame(1920, 1080, AV_PIX_FMT_NV12, false);
	struct pl_frame src_frame_720 = {};
	struct pl_frame src_frame_1080 = {};
	pl_tex src_tex_720[4] = {};
	pl_tex src_tex_1080[4] = {};
	if (!dst_tex || !ss_tex || !av_src_720 || !av_src_1080 ||
	    !pl_map_avframe(gpu, &src_frame_720, src_tex_720, av_src_720) ||
	    !pl_map_avframe(gpu, &src_frame_1080, src_tex_1080, av_src_1080)) {
		std::fprintf(stderr, "FAIL: frame/texture setup failed\n");
		return 1;
	}

	struct pl_frame dst_frame = makeRenderTargetFrame(dst_tex, 2560, 1440);
	struct pl_frame ss_frame = makeRenderTargetFrame(ss_tex, 3840, 2160);
	pl_renderer renderer = pl_renderer_create(log, gpu);
	pl_renderer present_renderer = pl_renderer_create(log, gpu);

	std::printf("libplacebo Vulkan upscaler benchmark (all 7 shaders parsed OK):\n");
	const int kFrames = 60;
	bool ok = true;
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_720, &dst_frame, nullptr, 0, "EwaLanczosSharp", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_720, &dst_frame, &fsr_hook, 1, "FSR", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_720, &dst_frame, &nis_hook, 1, "NIS", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_720, &dst_frame, &fsrcnnx8_hook, 1, "FSRCNNX8", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_720, &dst_frame, &fsrcnnx16_hook, 1, "FSRCNNX16", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_1080, &dst_frame, &cfl_hook, 1, "CfL_Prediction + EwaLanczosSharp", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_1080, &dst_frame, &ssim_hook, 1, "SSimDownscaler", kFrames);
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_1080, &dst_frame, &cas_hook, 1, "CAS", kFrames);

	const struct pl_hook *chain_hooks[] = { cfl_hook, fsrcnnx16_hook, ssim_hook, cas_hook };
	ok &= benchPlaceboHooks(gpu, renderer, &src_frame_1080, &dst_frame, chain_hooks, 4,
	                        "Chain: CfL+FSRCNNX16+SSim+CAS", kFrames);

	// 2-pass 4K supersampling benchmark: 1080p -> 4K (CfL + FSRCNNX16) -> 1440p (SSim + CAS)
	{
		const struct pl_hook *p1_hooks[] = { cfl_hook, fsrcnnx16_hook };
		const struct pl_hook *p2_hooks[] = { ssim_hook, cas_hook };
		struct pl_render_params p1 = pl_render_high_quality_params;
		p1.dither_params = nullptr;
		p1.hooks = p1_hooks;
		p1.num_hooks = 2;
		struct pl_render_params p2 = pl_render_high_quality_params;
		p2.upscaler = &pl_filter_bicubic;
		p2.downscaler = &pl_filter_ewa_lanczos;
		p2.hooks = p2_hooks;
		p2.num_hooks = 2;
		ok &= pl_render_image(renderer, &src_frame_1080, &ss_frame, &p1) &&
		      pl_render_image(present_renderer, &ss_frame, &dst_frame, &p2);
		pl_gpu_finish(gpu);
		auto t0 = std::chrono::steady_clock::now();
		for (int i = 0; i < kFrames; ++i) {
			ok &= pl_render_image(renderer, &src_frame_1080, &ss_frame, &p1) &&
			      pl_render_image(present_renderer, &ss_frame, &dst_frame, &p2);
			pl_gpu_finish(gpu);
		}
		auto t1 = std::chrono::steady_clock::now();
		double total_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
		std::printf("  %-34s %7.3f ms/frame  (%d frames, 1080p->4K->1440p)\n",
		            "2-Pass 4K SS: CfL+FSR16->SSim+CAS", total_ms / kFrames, kFrames);
	}

#ifdef Q_OS_WIN
	std::printf("\nD3D11 <-> Vulkan Zero-Copy Interop & RTX VSR check:\n");
	D3D11VkImporter importer;
	const bool interop_ok = importer.initialize(vk);
	std::printf("  D3D11VkImporter supported: %s\n", interop_ok ? "YES" : "NO");

	uint8_t vk_luid[8] = {};
	const uint8_t *target_luid = importer.getVkDeviceLuid(vk_luid) ? vk_luid : nullptr;

	RtxVsrProcessor vsr;
	if (vsr.initialize(nullptr) && vsr.isAvailable()) {
		vsr.setZeroCopyOutputEnabled(false);
		AVFrame *warm_sw = vsr.processFrame(av_src_1080, 2560, 1440);
		if (warm_sw) {
			av_frame_free(&warm_sw);
			auto t0 = std::chrono::steady_clock::now();
			for (int i = 0; i < kFrames; ++i) {
				AVFrame *out = vsr.processFrame(av_src_1080, 2560, 1440);
				if (!out) {
					ok = false;
					break;
				}
				av_frame_free(&out);
			}
			auto t1 = std::chrono::steady_clock::now();
			double total_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
			std::printf("  %-34s %7.3f ms/frame  (%d frames, 1920x1080 -> 2560x1440, SW readback)\n",
			            "RTX VSR (SW Staging)", total_ms / kFrames, kFrames);
		}

		if (interop_ok) {
			auto runVsrZeroCopyBench = [&](AVFrame *src_gpu_frame, uint32_t vsr_w, uint32_t vsr_h,
			                               const struct pl_hook *const *hooks, int num_hooks,
			                               const char *label, const char *desc) {
				AVFrame *warm = vsr.processFrame(src_gpu_frame, vsr_w, vsr_h);
				struct pl_frame zc_pl = {};
				if (!warm || !importer.mapFrame(warm, &zc_pl)) {
					std::fprintf(stderr, "FAIL: %s warmup failed\n", label);
					if (warm)
						av_frame_free(&warm);
					ok = false;
					return;
				}
				struct pl_render_params params = pl_render_high_quality_params;
				params.downscaler = &pl_filter_ewa_lanczos;
				params.hooks = hooks;
				params.num_hooks = num_hooks;
				ok &= pl_render_image(renderer, &zc_pl, &dst_frame, &params);
				pl_gpu_finish(gpu);
				importer.unmapFrame(warm);
				av_frame_free(&warm);

				auto t0 = std::chrono::steady_clock::now();
				for (int i = 0; i < kFrames; ++i) {
					AVFrame *out = vsr.processFrame(src_gpu_frame, vsr_w, vsr_h);
					struct pl_frame pf = {};
					if (!out || !importer.mapFrame(out, &pf) ||
					    !pl_render_image(renderer, &pf, &dst_frame, &params)) {
						std::fprintf(stderr, "FAIL: %s failed at frame %d\n", label, i);
						ok = false;
						if (out) {
							importer.unmapFrame(out);
							av_frame_free(&out);
						}
						break;
					}
					pl_gpu_finish(gpu);
					importer.unmapFrame(out);
					av_frame_free(&out);
				}
				auto t1 = std::chrono::steady_clock::now();
				double total_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
				double mean_r = 0.0, mean_g = 0.0, mean_b = 0.0;
				const bool px_ok = verifyRenderedRedPattern(gpu, dst_tex, &mean_r, &mean_g, &mean_b);
				if (!px_ok) {
					std::fprintf(stderr, "FAIL: %s pixel/color check failed (RGB=%.0f,%.0f,%.0f)\n",
					             label, mean_r, mean_g, mean_b);
					ok = false;
				}
				std::printf("  %-34s %7.3f ms/frame  (%d frames, %s, pixel_check=%s, RGB=(%.0f,%.0f,%.0f))\n",
				            label, total_ms / kFrames, kFrames, desc, px_ok ? "OK" : "FAIL",
				            mean_r, mean_g, mean_b);
			};

			// SDR NV12 -> BGRA zero-copy (2K & 4K SS)
			AVBufferRef *hw_dev_sdr = nullptr;
			AVBufferRef *hw_frames_sdr = nullptr;
			AVFrame *d3d_nv12 = createD3D11GpuFrame(1920, 1080, AV_PIX_FMT_NV12, false, target_luid, &hw_dev_sdr, &hw_frames_sdr);
			if (d3d_nv12) {
				vsr.shutdown();
				vsr.setZeroCopyOutputEnabled(true);
				const struct pl_hook *ss4k_hooks[] = { ssim_hook, cas_hook };
				runVsrZeroCopyBench(d3d_nv12, 2560, 1440, &cas_hook, 1,
				                    "RTX VSR (Zero-Copy D3D11->Vk)", "1920x1080 -> 2560x1440 + CAS");
				importer.clearCache();
				runVsrZeroCopyBench(d3d_nv12, 3840, 2160, ss4k_hooks, 2,
				                    "RTX VSR 4K SS (Zero-Copy)", "1080p->4K VSR->1440p SSim+CAS");
				importer.clearCache();
				vsr.shutdown();
				av_frame_free(&d3d_nv12);
				av_buffer_unref(&hw_frames_sdr);
				av_buffer_unref(&hw_dev_sdr);
			}

			// HDR10 P010 -> R10G10B10A2_UNORM zero-copy
			AVBufferRef *hw_dev_hdr = nullptr;
			AVBufferRef *hw_frames_hdr = nullptr;
			AVFrame *d3d_p010 = createD3D11GpuFrame(1920, 1080, AV_PIX_FMT_P010LE, true, target_luid, &hw_dev_hdr, &hw_frames_hdr);
			if (d3d_p010) {
				vsr.shutdown();
				vsr.setZeroCopyOutputEnabled(true);
				runVsrZeroCopyBench(d3d_p010, 2560, 1440, &cas_hook, 1,
				                    "RTX VSR HDR10 (Zero-Copy)", "1080p P010->1440p R10G10B10A2 + CAS");
				importer.clearCache();
				vsr.shutdown();
				av_frame_free(&d3d_p010);
				av_buffer_unref(&hw_frames_hdr);
				av_buffer_unref(&hw_dev_hdr);
			}
		}
		vsr.shutdown();
	} else {
		std::printf("  RTX VSR unavailable on this driver/GPU (hr=0x%lx)\n",
		            static_cast<unsigned long>(vsr.lastHResult()));
	}
	importer.shutdown();
#endif

	pl_renderer_destroy(&renderer);
	pl_renderer_destroy(&present_renderer);
	pl_tex_destroy(gpu, &dst_tex);
	pl_tex_destroy(gpu, &ss_tex);
	pl_unmap_avframe(gpu, &src_frame_720);
	pl_unmap_avframe(gpu, &src_frame_1080);
	for (pl_tex &t : src_tex_720)
		pl_tex_destroy(gpu, &t);
	for (pl_tex &t : src_tex_1080)
		pl_tex_destroy(gpu, &t);
	av_frame_free(&av_src_720);
	av_frame_free(&av_src_1080);
	pl_mpv_user_shader_destroy(&fsr_hook);
	pl_mpv_user_shader_destroy(&nis_hook);
	pl_mpv_user_shader_destroy(&fsrcnnx8_hook);
	pl_mpv_user_shader_destroy(&fsrcnnx16_hook);
	pl_mpv_user_shader_destroy(&cfl_hook);
	pl_mpv_user_shader_destroy(&ssim_hook);
	pl_mpv_user_shader_destroy(&cas_hook);
	pl_vulkan_destroy(&vk);
	pl_vk_inst_destroy(&vk_inst);
	pl_log_destroy(&log);

	return ok ? 0 : 1;
}
