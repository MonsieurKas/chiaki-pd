#include <QCoreApplication>
#include <QFile>
#include <QLoggingCategory>
#include <chrono>
#include <cstdio>
#include <cstring>

extern "C" {
#include <libavutil/frame.h>
#include <libplacebo/gpu.h>
#include <libplacebo/log.h>
#include <libplacebo/renderer.h>
#include <libplacebo/shaders/custom.h>
#include <libplacebo/utils/libav.h>
#include <libplacebo/vulkan.h>
}

#ifdef Q_OS_WIN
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

static AVFrame *createSyntheticNv12Frame(int w, int h)
{
	AVFrame *frame = av_frame_alloc();
	if (!frame)
		return nullptr;
	frame->format = AV_PIX_FMT_NV12;
	frame->width = w;
	frame->height = h;
	frame->colorspace = AVCOL_SPC_BT709;
	frame->color_range = AVCOL_RANGE_MPEG;
	if (av_frame_get_buffer(frame, 32) < 0) {
		av_frame_free(&frame);
		return nullptr;
	}
	for (int y = 0; y < h; ++y) {
		uint8_t *row = frame->data[0] + y * frame->linesize[0];
		for (int x = 0; x < w; ++x)
			row[x] = static_cast<uint8_t>(((x ^ y) & 0x7F) + 32);
	}
	for (int y = 0; y < h / 2; ++y)
		std::memset(frame->data[1] + y * frame->linesize[1], 128, static_cast<size_t>(w));
	return frame;
}

static bool benchPlaceboHook(pl_gpu gpu,
                             pl_renderer renderer,
                             const struct pl_frame *src,
                             struct pl_frame *dst,
                             const struct pl_hook *hook,
                             const char *label,
                             int frames)
{
	struct pl_render_params params = pl_render_high_quality_params;
	const struct pl_hook *hooks[] = { hook };
	if (hook) {
		params.hooks = hooks;
		params.num_hooks = 1;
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
	std::printf("  %-22s %7.3f ms/frame  (%d frames, 1280x720 -> 2560x1440)\n",
	            label, total_ms / frames, frames);
	return true;
}

int main(int argc, char **argv)
{
	QCoreApplication app(argc, argv);

	struct pl_log_params log_params = {};
	log_params.log_level = PL_LOG_WARN;
	pl_log log = pl_log_create(PL_API_VER, &log_params);

	struct pl_vk_inst_params inst_params = pl_vk_inst_default_params;
	pl_vk_inst vk_inst = pl_vk_inst_create(log, &inst_params);
	if (!vk_inst) {
		std::fprintf(stderr, "FAIL: pl_vk_inst_create failed\n");
		pl_log_destroy(&log);
		return 1;
	}

	struct pl_vulkan_params vk_params = pl_vulkan_default_params;
	vk_params.instance = vk_inst->instance;
	vk_params.get_proc_addr = vk_inst->get_proc_addr;
	vk_params.allow_software = false;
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
	if (!fsr_hook || !nis_hook || !fsrcnnx8_hook || !fsrcnnx16_hook) {
		pl_mpv_user_shader_destroy(&fsr_hook);
		pl_mpv_user_shader_destroy(&nis_hook);
		pl_mpv_user_shader_destroy(&fsrcnnx8_hook);
		pl_mpv_user_shader_destroy(&fsrcnnx16_hook);
		pl_vulkan_destroy(&vk);
		pl_vk_inst_destroy(&vk_inst);
		pl_log_destroy(&log);
		return 1;
	}

	AVFrame *av_src = createSyntheticNv12Frame(1280, 720);
	struct pl_frame src_frame = {};
	pl_tex src_tex[4] = {};
	if (!av_src || !pl_map_avframe(gpu, &src_frame, src_tex, av_src)) {
		std::fprintf(stderr, "FAIL: pl_map_avframe failed\n");
		av_frame_free(&av_src);
		return 1;
	}

	pl_fmt rgba_fmt = pl_find_named_fmt(gpu, "rgba8");
	struct pl_tex_params dst_tex_params = {};
	dst_tex_params.w = 2560;
	dst_tex_params.h = 1440;
	dst_tex_params.format = rgba_fmt;
	dst_tex_params.renderable = true;
	dst_tex_params.storable = true;
	pl_tex dst_tex = pl_tex_create(gpu, &dst_tex_params);
	if (!dst_tex) {
		std::fprintf(stderr, "FAIL: failed to create 2560x1440 rgba8 target texture\n");
		pl_unmap_avframe(gpu, &src_frame);
		av_frame_free(&av_src);
		return 1;
	}

	struct pl_frame dst_frame = {};
	dst_frame.num_planes = 1;
	dst_frame.planes[0].texture = dst_tex;
	dst_frame.planes[0].components = 4;
	dst_frame.planes[0].component_mapping[0] = 0;
	dst_frame.planes[0].component_mapping[1] = 1;
	dst_frame.planes[0].component_mapping[2] = 2;
	dst_frame.planes[0].component_mapping[3] = 3;
	dst_frame.crop = { 0.0f, 0.0f, 2560.0f, 1440.0f };
	dst_frame.repr = pl_color_repr_unknown;
	dst_frame.color = pl_color_space_srgb;

	pl_renderer renderer = pl_renderer_create(log, gpu);
	std::printf("libplacebo Vulkan upscaler benchmark (all shaders parsed OK):\n");
	const int kFrames = 60;
	bool ok = true;
	ok &= benchPlaceboHook(gpu, renderer, &src_frame, &dst_frame, nullptr, "EwaLanczosSharp", kFrames);
	ok &= benchPlaceboHook(gpu, renderer, &src_frame, &dst_frame, fsr_hook, "FSR", kFrames);
	ok &= benchPlaceboHook(gpu, renderer, &src_frame, &dst_frame, nis_hook, "NIS", kFrames);
	ok &= benchPlaceboHook(gpu, renderer, &src_frame, &dst_frame, fsrcnnx8_hook, "FSRCNNX8", kFrames);
	ok &= benchPlaceboHook(gpu, renderer, &src_frame, &dst_frame, fsrcnnx16_hook, "FSRCNNX16", kFrames);

	pl_renderer_destroy(&renderer);
	pl_tex_destroy(gpu, &dst_tex);
	pl_unmap_avframe(gpu, &src_frame);
	for (pl_tex &t : src_tex)
		pl_tex_destroy(gpu, &t);
	pl_mpv_user_shader_destroy(&fsr_hook);
	pl_mpv_user_shader_destroy(&nis_hook);
	pl_mpv_user_shader_destroy(&fsrcnnx8_hook);
	pl_mpv_user_shader_destroy(&fsrcnnx16_hook);
	pl_vulkan_destroy(&vk);
	pl_vk_inst_destroy(&vk_inst);
	pl_log_destroy(&log);

#ifdef Q_OS_WIN
	std::printf("\nNVIDIA RTX Video Super Resolution (D3D11) check:\n");
	RtxVsrProcessor vsr;
	if (vsr.initialize(nullptr) && vsr.isAvailable()) {
		AVFrame *warm = vsr.processFrame(av_src, 2560, 1440);
		if (!warm || warm->width != 2560 || warm->height != 1440 || warm->format != AV_PIX_FMT_BGRA) {
			std::fprintf(stderr, "FAIL: RTX VSR processFrame returned invalid output (hr=0x%lx)\n",
			             static_cast<unsigned long>(vsr.lastHResult()));
			av_frame_free(&warm);
			av_frame_free(&av_src);
			return 1;
		}
		av_frame_free(&warm);

		auto t0 = std::chrono::steady_clock::now();
		for (int i = 0; i < kFrames; ++i) {
			AVFrame *out = vsr.processFrame(av_src, 2560, 1440);
			if (!out) {
				std::fprintf(stderr, "FAIL: RTX VSR failed at frame %d (hr=0x%lx)\n",
				             i, static_cast<unsigned long>(vsr.lastHResult()));
				av_frame_free(&av_src);
				return 1;
			}
			av_frame_free(&out);
		}
		auto t1 = std::chrono::steady_clock::now();
		double total_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
		std::printf("  %-22s %7.3f ms/frame  (%d frames, 1280x720 -> 2560x1440, SW upload+readback)\n",
		            "RTX VSR (D3D11)", total_ms / kFrames, kFrames);
	} else {
		std::printf("  RTX VSR unavailable on this driver/GPU (hr=0x%lx)\n",
		            static_cast<unsigned long>(vsr.lastHResult()));
	}
#endif

	av_frame_free(&av_src);
	return ok ? 0 : 1;
}
