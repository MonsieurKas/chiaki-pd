#ifndef CHIAKI_RTX_VSR_PROCESSOR_H
#define CHIAKI_RTX_VSR_PROCESSOR_H

#include <QtGlobal>

#ifdef Q_OS_WIN

#include <cstdint>
#include <d3d11.h>
#include <d3d11_1.h>
#include <dxgi1_2.h>
#include <dxgicommon.h>

extern "C" {
#include <libavutil/frame.h>
}

/**
 * Windows NVIDIA RTX Video Super Resolution (VSR) processor backed by
 * D3D11 VideoProcessorSetStreamExtension using NVIDIA's PPE interface GUID.
 * Falls back gracefully (isAvailable() == false) on non-RTX hardware/drivers
 * or when VSR extension setup fails.
 */
class RtxVsrProcessor
{
public:
	RtxVsrProcessor() = default;
	~RtxVsrProcessor();

	RtxVsrProcessor(const RtxVsrProcessor &) = delete;
	RtxVsrProcessor &operator=(const RtxVsrProcessor &) = delete;

	bool initialize(ID3D11Device *external_device = nullptr);
	void shutdown();

	bool isInitialized() const { return initialized_; }
	bool isAvailable() const { return available_; }
	long lastHResult() const { return static_cast<long>(last_hr_); }

	/**
	 * Upscale src_frame to dst_w x dst_h using RTX VSR when dst > src.
	 * Accepts AV_PIX_FMT_D3D11 (zero-copy input) or software NV12/YUV420P/P010LE.
	 * Returns a newly allocated AV_PIX_FMT_BGRA AVFrame on success, or nullptr
	 * if upscaling is not needed, VSR is unavailable, or processing fails.
	 *
	 * TODO: Add PL_HANDLE_WIN32 shared-handle interop to avoid the staging readback
	 * when libplacebo Vulkan supports importing the D3D11 output texture directly.
	 */
	AVFrame *processFrame(const AVFrame *src_frame, uint32_t dst_w, uint32_t dst_h);

private:
	bool ensurePipeline(uint32_t src_w, uint32_t src_h, uint32_t dst_w, uint32_t dst_h,
	                    DXGI_FORMAT src_fmt, DXGI_FORMAT dst_fmt);
	void releasePipeline();
	bool applyVsrExtension();
	bool uploadSoftwareFrame(const AVFrame *src_frame, DXGI_FORMAT src_fmt);

	ID3D11Device *device_ = nullptr;
	ID3D11DeviceContext *context_ = nullptr;
	ID3D11VideoDevice *video_device_ = nullptr;
	ID3D11VideoContext *video_context_ = nullptr;
	ID3D11VideoContext1 *video_context1_ = nullptr;
	bool owns_device_ = false;

	ID3D11VideoProcessorEnumerator *vp_enum_ = nullptr;
	ID3D11VideoProcessor *vp_ = nullptr;
	ID3D11Texture2D *upload_tex_ = nullptr;
	ID3D11Texture2D *upload_staging_tex_ = nullptr;
	ID3D11Texture2D *output_tex_ = nullptr;
	ID3D11Texture2D *readback_staging_tex_ = nullptr;
	ID3D11VideoProcessorOutputView *output_view_ = nullptr;

	uint32_t pipe_src_w_ = 0;
	uint32_t pipe_src_h_ = 0;
	uint32_t pipe_dst_w_ = 0;
	uint32_t pipe_dst_h_ = 0;
	DXGI_FORMAT pipe_src_fmt_ = DXGI_FORMAT_UNKNOWN;
	DXGI_FORMAT pipe_dst_fmt_ = DXGI_FORMAT_UNKNOWN;

	bool initialized_ = false;
	bool available_ = false;
	HRESULT last_hr_ = S_OK;
};

#endif // Q_OS_WIN

#endif // CHIAKI_RTX_VSR_PROCESSOR_H
