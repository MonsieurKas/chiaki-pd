#include "rtxvsrprocessor.h"

#ifdef Q_OS_WIN

#include <QLoggingCategory>
#include <cstring>

extern "C" {
#include <libavutil/hwcontext.h>
#include <libavutil/hwcontext_d3d11va.h>
#include <libavutil/imgutils.h>
}

Q_DECLARE_LOGGING_CATEGORY(chiakiGui)

namespace {

// NVIDIA Video Processor Private Extension (PPE) interface GUID
// {D43CE1B3-1F4B-48AC-BAEE-C3C25375E6F7}
static const GUID kNvidiaPpeInterfaceGuid = {
	0xD43CE1B3, 0x1F4B, 0x48AC,
	{ 0xBA, 0xEE, 0xC3, 0xC2, 0x53, 0x75, 0xE6, 0xF7 }
};

struct NvidiaVsrStreamExtension {
	UINT version;
	UINT method; // 2 = Video Super Resolution
	UINT enable; // 1 = enable, 0 = disable
};

template <typename T>
void safeRelease(T *&ptr)
{
	if (ptr) {
		ptr->Release();
		ptr = nullptr;
	}
}

void closeHandleSafe(HANDLE &h)
{
	if (h && h != INVALID_HANDLE_VALUE) {
		CloseHandle(h);
		h = nullptr;
	}
}

IDXGIAdapter1 *findNvidiaAdapter()
{
	IDXGIFactory1 *factory = nullptr;
	if (FAILED(CreateDXGIFactory1(IID_IDXGIFactory1, reinterpret_cast<void **>(&factory))))
		return nullptr;

	IDXGIAdapter1 *selected = nullptr;
	for (UINT i = 0;; ++i) {
		IDXGIAdapter1 *adapter = nullptr;
		if (factory->EnumAdapters1(i, &adapter) == DXGI_ERROR_NOT_FOUND)
			break;
		DXGI_ADAPTER_DESC1 desc = {};
		if (SUCCEEDED(adapter->GetDesc1(&desc)) && desc.VendorId == 0x10DE) {
			selected = adapter;
			break;
		}
		adapter->Release();
	}
	factory->Release();
	return selected;
}

} // namespace

RtxVsrProcessor::ZeroCopyKeepAlive::~ZeroCopyKeepAlive()
{
	for (size_t i = 0; i < kZeroCopyRingSize; ++i) {
		safeRelease(output_view[i]);
		closeHandleSafe(output_handles[i]);
		safeRelease(output_tex[i]);
	}
	closeHandleSafe(fence_event);
	safeRelease(completion_fence);
	safeRelease(context4);
	safeRelease(device5);
	safeRelease(context);
	safeRelease(device);
}

RtxVsrProcessor::~RtxVsrProcessor()
{
	shutdown();
}

void RtxVsrProcessor::setZeroCopyOutputEnabled(bool enabled)
{
	if (zero_copy_enabled_ != enabled) {
		zero_copy_enabled_ = enabled;
		logged_zero_copy_mode_ = false;
	}
}

bool RtxVsrProcessor::initialize(ID3D11Device *external_device)
{
	if (initialized_ && external_device == device_)
		return available_;

	shutdown();

	if (external_device) {
		device_ = external_device;
		device_->AddRef();
		device_->GetImmediateContext(&context_);
		owns_device_ = false;
	} else {
		IDXGIAdapter1 *nvidia_adapter = findNvidiaAdapter();
		if (!nvidia_adapter) {
			last_hr_ = DXGI_ERROR_NOT_FOUND;
			initialized_ = true;
			available_ = false;
			qCInfo(chiakiGui) << "RTX VSR: no NVIDIA DXGI adapter found";
			return false;
		}

		const UINT flags = D3D11_CREATE_DEVICE_VIDEO_SUPPORT | D3D11_CREATE_DEVICE_BGRA_SUPPORT;
		const D3D_FEATURE_LEVEL levels[] = { D3D_FEATURE_LEVEL_11_1, D3D_FEATURE_LEVEL_11_0 };
		D3D_FEATURE_LEVEL actual_level = D3D_FEATURE_LEVEL_11_0;
		last_hr_ = D3D11CreateDevice(
			nvidia_adapter,
			D3D_DRIVER_TYPE_UNKNOWN,
			nullptr,
			flags,
			levels,
			2,
			D3D11_SDK_VERSION,
			&device_,
			&actual_level,
			&context_);
		nvidia_adapter->Release();
		if (FAILED(last_hr_) || !device_ || !context_) {
			qCWarning(chiakiGui) << "RTX VSR: D3D11CreateDevice failed hr=" << Qt::hex << static_cast<unsigned long>(last_hr_);
			shutdown();
			initialized_ = true;
			available_ = false;
			return false;
		}
		owns_device_ = true;
	}

	if (!context_) {
		last_hr_ = E_FAIL;
		shutdown();
		initialized_ = true;
		available_ = false;
		return false;
	}

	last_hr_ = device_->QueryInterface(IID_ID3D11VideoDevice, reinterpret_cast<void **>(&video_device_));
	if (FAILED(last_hr_) || !video_device_) {
		qCWarning(chiakiGui) << "RTX VSR: QueryInterface(ID3D11VideoDevice) failed hr=" << Qt::hex << static_cast<unsigned long>(last_hr_);
		shutdown();
		initialized_ = true;
		available_ = false;
		return false;
	}

	last_hr_ = context_->QueryInterface(IID_ID3D11VideoContext, reinterpret_cast<void **>(&video_context_));
	if (FAILED(last_hr_) || !video_context_) {
		qCWarning(chiakiGui) << "RTX VSR: QueryInterface(ID3D11VideoContext) failed hr=" << Qt::hex << static_cast<unsigned long>(last_hr_);
		shutdown();
		initialized_ = true;
		available_ = false;
		return false;
	}
	// Optional D3D11.1 video context for explicit SDR/HDR10 color space configuration
	(void)context_->QueryInterface(IID_ID3D11VideoContext1, reinterpret_cast<void **>(&video_context1_));

	// Optional D3D11.4 fence interfaces for zero-copy Vulkan interop
	if (SUCCEEDED(device_->QueryInterface(IID_ID3D11Device5, reinterpret_cast<void **>(&device5_))) &&
	    SUCCEEDED(context_->QueryInterface(IID_ID3D11DeviceContext4, reinterpret_cast<void **>(&context4_))) &&
	    device5_ && context4_) {
		zero_copy_capable_ = true;
	} else {
		safeRelease(device5_);
		safeRelease(context4_);
		zero_copy_capable_ = false;
	}

	// Probe support with a standard 720p -> 1440p video processor setup
	if (!ensurePipeline(1280, 720, 2560, 1440, DXGI_FORMAT_NV12, DXGI_FORMAT_B8G8R8A8_UNORM, false)) {
		qCWarning(chiakiGui) << "RTX VSR: probe pipeline failed hr=" << Qt::hex << static_cast<unsigned long>(last_hr_);
		shutdown();
		initialized_ = true;
		available_ = false;
		return false;
	}

	initialized_ = true;
	available_ = true;
	qCInfo(chiakiGui) << "RTX VSR: initialized successfully on NVIDIA D3D11 VideoProcessor"
	                  << (zero_copy_capable_ ? "(D3D11.4 fence interop ready)" : "(staging readback)");
	return true;
}

void RtxVsrProcessor::releasePipeline()
{
	zc_state_.reset();
	zc_cursor_ = 0;
	zc_d3d_fence_val_ = 0;
	pipe_zero_copy_ = false;

	safeRelease(output_view_);
	safeRelease(readback_staging_tex_);
	safeRelease(output_tex_);
	safeRelease(upload_staging_tex_);
	safeRelease(upload_tex_);
	safeRelease(vp_);
	safeRelease(vp_enum_);
	pipe_src_w_ = 0;
	pipe_src_h_ = 0;
	pipe_dst_w_ = 0;
	pipe_dst_h_ = 0;
	pipe_src_fmt_ = DXGI_FORMAT_UNKNOWN;
	pipe_dst_fmt_ = DXGI_FORMAT_UNKNOWN;
}

void RtxVsrProcessor::shutdown()
{
	releasePipeline();
	safeRelease(video_context1_);
	safeRelease(video_context_);
	safeRelease(video_device_);
	safeRelease(context4_);
	safeRelease(device5_);
	safeRelease(context_);
	safeRelease(device_);
	owns_device_ = false;
	zero_copy_capable_ = false;
	logged_zero_copy_mode_ = false;
	initialized_ = false;
	available_ = false;
}

bool RtxVsrProcessor::applyVsrExtension()
{
	if (!video_context_ || !vp_)
		return false;

	NvidiaVsrStreamExtension ext = { 1, 2, 1 };
	last_hr_ = video_context_->VideoProcessorSetStreamExtension(
		vp_,
		0,
		&kNvidiaPpeInterfaceGuid,
		sizeof(ext),
		&ext);
	if (FAILED(last_hr_)) {
		qCWarning(chiakiGui) << "RTX VSR: VideoProcessorSetStreamExtension failed hr="
		                     << Qt::hex << static_cast<unsigned long>(last_hr_);
		return false;
	}
	return true;
}

bool RtxVsrProcessor::ensurePipeline(uint32_t src_w, uint32_t src_h, uint32_t dst_w, uint32_t dst_h,
                                     DXGI_FORMAT src_fmt, DXGI_FORMAT dst_fmt, bool use_zero_copy_out)
{
	if (!video_device_ || !video_context_ || !device_)
		return false;

	const bool effective_zc = use_zero_copy_out && zero_copy_capable_ && device5_ && context4_;

	if (vp_ && pipe_src_w_ == src_w && pipe_src_h_ == src_h &&
	    pipe_dst_w_ == dst_w && pipe_dst_h_ == dst_h &&
	    pipe_src_fmt_ == src_fmt && pipe_dst_fmt_ == dst_fmt &&
	    pipe_zero_copy_ == effective_zc) {
		return true;
	}

	releasePipeline();

	D3D11_VIDEO_PROCESSOR_CONTENT_DESC content_desc = {};
	content_desc.InputFrameFormat = D3D11_VIDEO_FRAME_FORMAT_PROGRESSIVE;
	content_desc.InputWidth = src_w;
	content_desc.InputHeight = src_h;
	content_desc.OutputWidth = dst_w;
	content_desc.OutputHeight = dst_h;
	content_desc.Usage = D3D11_VIDEO_USAGE_PLAYBACK_NORMAL;

	last_hr_ = video_device_->CreateVideoProcessorEnumerator(&content_desc, &vp_enum_);
	if (FAILED(last_hr_) || !vp_enum_)
		return false;

	last_hr_ = video_device_->CreateVideoProcessor(vp_enum_, 0, &vp_);
	if (FAILED(last_hr_) || !vp_)
		return false;

	if (!applyVsrExtension())
		return false;

	if (effective_zc) {
		auto zc = std::make_shared<ZeroCopyKeepAlive>();
		zc->device = device_;
		zc->device->AddRef();
		zc->context = context_;
		zc->context->AddRef();
		zc->device5 = device5_;
		zc->device5->AddRef();
		zc->context4 = context4_;
		zc->context4->AddRef();

		last_hr_ = device5_->CreateFence(
			0, static_cast<D3D11_FENCE_FLAG>(0), IID_ID3D11Fence,
			reinterpret_cast<void **>(&zc->completion_fence));
		if (FAILED(last_hr_)) {
			last_hr_ = device5_->CreateFence(
				0, D3D11_FENCE_FLAG_SHARED, IID_ID3D11Fence,
				reinterpret_cast<void **>(&zc->completion_fence));
		}
		bool zc_ok = SUCCEEDED(last_hr_) && zc->completion_fence != nullptr;
		if (zc_ok) {
			zc->fence_event = CreateEventW(nullptr, FALSE, FALSE, nullptr);
			if (!zc->fence_event)
				zc_ok = false;
		}

		D3D11_TEXTURE2D_DESC out_desc = {};
		out_desc.Width = dst_w;
		out_desc.Height = dst_h;
		out_desc.MipLevels = 1;
		out_desc.ArraySize = 1;
		out_desc.Format = dst_fmt;
		out_desc.SampleDesc.Count = 1;
		out_desc.Usage = D3D11_USAGE_DEFAULT;
		out_desc.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
		out_desc.MiscFlags = D3D11_RESOURCE_MISC_SHARED | D3D11_RESOURCE_MISC_SHARED_NTHANDLE;

		for (size_t i = 0; zc_ok && i < kZeroCopyRingSize; ++i) {
			last_hr_ = device_->CreateTexture2D(&out_desc, nullptr, &zc->output_tex[i]);
			if (FAILED(last_hr_) || !zc->output_tex[i]) {
				zc_ok = false;
				break;
			}
			IDXGIResource1 *res1 = nullptr;
			last_hr_ = zc->output_tex[i]->QueryInterface(IID_IDXGIResource1, reinterpret_cast<void **>(&res1));
			if (FAILED(last_hr_) || !res1) {
				zc_ok = false;
				break;
			}
			last_hr_ = res1->CreateSharedHandle(
				nullptr, DXGI_SHARED_RESOURCE_READ | DXGI_SHARED_RESOURCE_WRITE, nullptr, &zc->output_handles[i]);
			res1->Release();
			if (FAILED(last_hr_) || !zc->output_handles[i]) {
				zc_ok = false;
				break;
			}

			D3D11_VIDEO_PROCESSOR_OUTPUT_VIEW_DESC vpov_desc = {};
			vpov_desc.ViewDimension = D3D11_VPOV_DIMENSION_TEXTURE2D;
			vpov_desc.Texture2D.MipSlice = 0;
			last_hr_ = video_device_->CreateVideoProcessorOutputView(
				zc->output_tex[i], vp_enum_, &vpov_desc, &zc->output_view[i]);
			if (FAILED(last_hr_) || !zc->output_view[i]) {
				zc_ok = false;
				break;
			}
		}

		if (zc_ok) {
			zc_state_ = std::move(zc);
			zc_generation_ = nextD3D11VkGeneration();
			zc_cursor_ = 0;
			zc_d3d_fence_val_ = 0;
			pipe_zero_copy_ = true;
		} else {
			qCWarning(chiakiGui) << "RTX VSR: zero-copy shared output setup failed (hr="
			                     << Qt::hex << static_cast<unsigned long>(last_hr_)
			                     << "), falling back to staging readback";
			zero_copy_capable_ = false;
			pipe_zero_copy_ = false;
		}
	}

	if (!pipe_zero_copy_) {
		// Create output render target texture for VideoProcessorOutputView
		D3D11_TEXTURE2D_DESC out_desc = {};
		out_desc.Width = dst_w;
		out_desc.Height = dst_h;
		out_desc.MipLevels = 1;
		out_desc.ArraySize = 1;
		out_desc.Format = dst_fmt;
		out_desc.SampleDesc.Count = 1;
		out_desc.Usage = D3D11_USAGE_DEFAULT;
		out_desc.BindFlags = D3D11_BIND_RENDER_TARGET;

		last_hr_ = device_->CreateTexture2D(&out_desc, nullptr, &output_tex_);
		if (FAILED(last_hr_) || !output_tex_)
			return false;

		D3D11_VIDEO_PROCESSOR_OUTPUT_VIEW_DESC vpov_desc = {};
		vpov_desc.ViewDimension = D3D11_VPOV_DIMENSION_TEXTURE2D;
		vpov_desc.Texture2D.MipSlice = 0;

		last_hr_ = video_device_->CreateVideoProcessorOutputView(output_tex_, vp_enum_, &vpov_desc, &output_view_);
		if (FAILED(last_hr_) || !output_view_)
			return false;

		D3D11_TEXTURE2D_DESC readback_desc = out_desc;
		readback_desc.Usage = D3D11_USAGE_STAGING;
		readback_desc.BindFlags = 0;
		readback_desc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;

		last_hr_ = device_->CreateTexture2D(&readback_desc, nullptr, &readback_staging_tex_);
		if (FAILED(last_hr_) || !readback_staging_tex_)
			return false;
	}

	// Create GPU input + staging upload textures for software-decoded frames
	D3D11_TEXTURE2D_DESC in_desc = {};
	in_desc.Width = src_w;
	in_desc.Height = src_h;
	in_desc.MipLevels = 1;
	in_desc.ArraySize = 1;
	in_desc.Format = src_fmt;
	in_desc.SampleDesc.Count = 1;
	in_desc.Usage = D3D11_USAGE_DEFAULT;
	in_desc.BindFlags = D3D11_BIND_DECODER;

	last_hr_ = device_->CreateTexture2D(&in_desc, nullptr, &upload_tex_);
	if (FAILED(last_hr_) || !upload_tex_) {
		// Retry without D3D11_BIND_DECODER if driver prefers plain shader/video resource
		in_desc.BindFlags = 0;
		last_hr_ = device_->CreateTexture2D(&in_desc, nullptr, &upload_tex_);
		if (FAILED(last_hr_) || !upload_tex_)
			return false;
	}

	D3D11_TEXTURE2D_DESC up_staging_desc = in_desc;
	up_staging_desc.Usage = D3D11_USAGE_STAGING;
	up_staging_desc.BindFlags = 0;
	up_staging_desc.CPUAccessFlags = D3D11_CPU_ACCESS_WRITE;

	last_hr_ = device_->CreateTexture2D(&up_staging_desc, nullptr, &upload_staging_tex_);
	if (FAILED(last_hr_) || !upload_staging_tex_)
		return false;

	RECT src_rect = { 0, 0, static_cast<LONG>(src_w), static_cast<LONG>(src_h) };
	RECT dst_rect = { 0, 0, static_cast<LONG>(dst_w), static_cast<LONG>(dst_h) };
	video_context_->VideoProcessorSetStreamFrameFormat(vp_, 0, D3D11_VIDEO_FRAME_FORMAT_PROGRESSIVE);
	video_context_->VideoProcessorSetStreamSourceRect(vp_, 0, TRUE, &src_rect);
	video_context_->VideoProcessorSetStreamDestRect(vp_, 0, TRUE, &dst_rect);
	video_context_->VideoProcessorSetOutputTargetRect(vp_, TRUE, &dst_rect);

	pipe_src_w_ = src_w;
	pipe_src_h_ = src_h;
	pipe_dst_w_ = dst_w;
	pipe_dst_h_ = dst_h;
	pipe_src_fmt_ = src_fmt;
	pipe_dst_fmt_ = dst_fmt;
	return true;
}

bool RtxVsrProcessor::uploadSoftwareFrame(const AVFrame *src_frame, DXGI_FORMAT src_fmt)
{
	if (!upload_staging_tex_ || !upload_tex_ || !context_)
		return false;

	D3D11_MAPPED_SUBRESOURCE mapped = {};
	last_hr_ = context_->Map(upload_staging_tex_, 0, D3D11_MAP_WRITE, 0, &mapped);
	if (FAILED(last_hr_))
		return false;

	const uint32_t w = static_cast<uint32_t>(src_frame->width);
	const uint32_t h = static_cast<uint32_t>(src_frame->height);
	uint8_t *dst_y = static_cast<uint8_t *>(mapped.pData);
	uint8_t *dst_uv = dst_y + static_cast<size_t>(mapped.RowPitch) * h;

	if (src_fmt == DXGI_FORMAT_NV12) {
		for (uint32_t y = 0; y < h; ++y)
			std::memcpy(dst_y + y * mapped.RowPitch, src_frame->data[0] + y * src_frame->linesize[0], w);

		if (src_frame->format == AV_PIX_FMT_NV12) {
			for (uint32_t y = 0; y < h / 2; ++y)
				std::memcpy(dst_uv + y * mapped.RowPitch, src_frame->data[1] + y * src_frame->linesize[1], w);
		} else {
			// AV_PIX_FMT_YUV420P -> interleave U & V into NV12 UV plane
			const uint32_t cw = w / 2;
			const uint32_t ch = h / 2;
			for (uint32_t y = 0; y < ch; ++y) {
				const uint8_t *u = src_frame->data[1] + y * src_frame->linesize[1];
				const uint8_t *v = src_frame->data[2] + y * src_frame->linesize[2];
				uint8_t *uv = dst_uv + y * mapped.RowPitch;
				for (uint32_t x = 0; x < cw; ++x) {
					uv[x * 2 + 0] = u[x];
					uv[x * 2 + 1] = v[x];
				}
			}
		}
	} else if (src_fmt == DXGI_FORMAT_P010) {
		for (uint32_t y = 0; y < h; ++y)
			std::memcpy(dst_y + y * mapped.RowPitch, src_frame->data[0] + y * src_frame->linesize[0], w * 2);
		for (uint32_t y = 0; y < h / 2; ++y)
			std::memcpy(dst_uv + y * mapped.RowPitch, src_frame->data[1] + y * src_frame->linesize[1], w * 2);
	} else {
		context_->Unmap(upload_staging_tex_, 0);
		return false;
	}

	context_->Unmap(upload_staging_tex_, 0);
	context_->CopyResource(upload_tex_, upload_staging_tex_);
	return true;
}

AVFrame *RtxVsrProcessor::processFrame(const AVFrame *src_frame, uint32_t dst_w, uint32_t dst_h)
{
	if (!src_frame || src_frame->width <= 0 || src_frame->height <= 0)
		return nullptr;

	const uint32_t src_w = static_cast<uint32_t>(src_frame->width);
	const uint32_t src_h = static_cast<uint32_t>(src_frame->height);
	if (dst_w <= src_w && dst_h <= src_h)
		return nullptr;

	// Ensure even dimensions for YUV video processor input
	const uint32_t aligned_dst_w = dst_w & ~1u;
	const uint32_t aligned_dst_h = dst_h & ~1u;
	if (aligned_dst_w == 0 || aligned_dst_h == 0)
		return nullptr;

	bool is_d3d11_frame = (src_frame->format == AV_PIX_FMT_D3D11 && src_frame->hw_frames_ctx);
	AVD3D11VADeviceContext *d3d_ctx = nullptr;
	ID3D11Texture2D *input_tex = nullptr;
	UINT input_subresource = 0;
	DXGI_FORMAT src_fmt = DXGI_FORMAT_NV12;

	if (is_d3d11_frame) {
		auto *frames_ctx = reinterpret_cast<AVHWFramesContext *>(src_frame->hw_frames_ctx->data);
		d3d_ctx = reinterpret_cast<AVD3D11VADeviceContext *>(frames_ctx->device_ctx->hwctx);
		if (!d3d_ctx || !d3d_ctx->device)
			return nullptr;
		if (!initialized_ || device_ != d3d_ctx->device) {
			if (!initialize(d3d_ctx->device))
				return nullptr;
		}
		input_tex = reinterpret_cast<ID3D11Texture2D *>(src_frame->data[0]);
		input_subresource = static_cast<UINT>(reinterpret_cast<uintptr_t>(src_frame->data[1]));
		if (!input_tex)
			return nullptr;
		D3D11_TEXTURE2D_DESC desc = {};
		input_tex->GetDesc(&desc);
		src_fmt = desc.Format;
	} else {
		if (!initialized_ && !initialize(nullptr))
			return nullptr;
		if (!available_)
			return nullptr;

		switch (src_frame->format) {
		case AV_PIX_FMT_NV12:
		case AV_PIX_FMT_YUV420P:
			src_fmt = DXGI_FORMAT_NV12;
			break;
		case AV_PIX_FMT_P010LE:
			src_fmt = DXGI_FORMAT_P010;
			break;
		default:
			return nullptr;
		}
	}

	if (!available_)
		return nullptr;

	const bool is_hdr10 = (src_fmt == DXGI_FORMAT_P010)
		|| (src_frame->color_trc == AVCOL_TRC_SMPTE2084)
		|| (src_frame->color_primaries == AVCOL_PRI_BT2020);
	if (is_hdr10 && !video_context1_) {
		// Preserve 10-bit PQ HDR10 via NIS/libplacebo if D3D11.1 color space APIs are unavailable.
		last_hr_ = E_NOINTERFACE;
		return nullptr;
	}

	auto lockGuard = [d3d_ctx](bool lock) {
		if (d3d_ctx && d3d_ctx->lock) {
			if (lock)
				d3d_ctx->lock(d3d_ctx->lock_ctx);
			else if (d3d_ctx->unlock)
				d3d_ctx->unlock(d3d_ctx->lock_ctx);
		}
	};

	lockGuard(true);

	const DXGI_FORMAT dst_fmt = is_hdr10 ? DXGI_FORMAT_R10G10B10A2_UNORM : DXGI_FORMAT_B8G8R8A8_UNORM;
	const AVPixelFormat out_pix_fmt = is_hdr10 ? AV_PIX_FMT_X2BGR10LE : AV_PIX_FMT_BGRA;
	if (!ensurePipeline(src_w, src_h, aligned_dst_w, aligned_dst_h, src_fmt, dst_fmt, zero_copy_enabled_)) {
		lockGuard(false);
		return nullptr;
	}

	if (!is_d3d11_frame) {
		if (!uploadSoftwareFrame(src_frame, src_fmt)) {
			lockGuard(false);
			return nullptr;
		}
		input_tex = upload_tex_;
		input_subresource = 0;
	}

	if (video_context1_) {
		const bool full_range = src_frame->color_range == AVCOL_RANGE_JPEG;
		const DXGI_COLOR_SPACE_TYPE in_csp = is_hdr10
			? DXGI_COLOR_SPACE_YCBCR_STUDIO_G2084_LEFT_P2020
			: (full_range ? DXGI_COLOR_SPACE_YCBCR_FULL_G22_LEFT_P709 : DXGI_COLOR_SPACE_YCBCR_STUDIO_G22_LEFT_P709);
		const DXGI_COLOR_SPACE_TYPE out_csp = is_hdr10
			? DXGI_COLOR_SPACE_RGB_FULL_G2084_NONE_P2020
			: DXGI_COLOR_SPACE_RGB_FULL_G22_NONE_P709;
		video_context1_->VideoProcessorSetStreamColorSpace1(vp_, 0, in_csp);
		video_context1_->VideoProcessorSetOutputColorSpace1(vp_, out_csp);
	}

	D3D11_VIDEO_PROCESSOR_INPUT_VIEW_DESC vpiv_desc = {};
	vpiv_desc.FourCC = 0;
	vpiv_desc.ViewDimension = D3D11_VPIV_DIMENSION_TEXTURE2D;
	vpiv_desc.Texture2D.MipSlice = 0;
	vpiv_desc.Texture2D.ArraySlice = input_subresource;

	ID3D11VideoProcessorInputView *input_view = nullptr;
	last_hr_ = video_device_->CreateVideoProcessorInputView(input_tex, vp_enum_, &vpiv_desc, &input_view);
	if (FAILED(last_hr_) || !input_view) {
		lockGuard(false);
		return nullptr;
	}

	D3D11_VIDEO_PROCESSOR_STREAM stream = {};
	stream.Enable = TRUE;
	stream.pInputSurface = input_view;

	if (pipe_zero_copy_ && zc_state_) {
		if (!logged_zero_copy_mode_) {
			logged_zero_copy_mode_ = true;
			qCInfo(chiakiGui) << "RTX VSR: using zero-copy D3D11->Vulkan shared texture output"
			                  << aligned_dst_w << "x" << aligned_dst_h;
		}
		const uint32_t slot_idx = zc_cursor_ % kZeroCopyRingSize;
		zc_cursor_++;

		last_hr_ = video_context_->VideoProcessorBlt(vp_, zc_state_->output_view[slot_idx], 0, 1, &stream);
		input_view->Release();
		if (FAILED(last_hr_)) {
			lockGuard(false);
			return nullptr;
		}

		const uint64_t ready_val = ++zc_d3d_fence_val_;
		zc_state_->context4->Signal(zc_state_->completion_fence, ready_val);
		zc_state_->context->Flush();
		if (zc_state_->completion_fence->GetCompletedValue() < ready_val) {
			if (SUCCEEDED(zc_state_->completion_fence->SetEventOnCompletion(ready_val, zc_state_->fence_event)))
				WaitForSingleObject(zc_state_->fence_event, 1000);
		}

		HANDLE dup_tex_handle = nullptr;
		if (!DuplicateHandle(GetCurrentProcess(), zc_state_->output_handles[slot_idx],
		                     GetCurrentProcess(), &dup_tex_handle, 0, FALSE, DUPLICATE_SAME_ACCESS)) {
			lockGuard(false);
			return nullptr;
		}

		lockGuard(false);

		auto slot = std::make_shared<D3D11VkSharedSlot>();
		slot->generation = zc_generation_;
		slot->slot_index = slot_idx;
		slot->width = aligned_dst_w;
		slot->height = aligned_dst_h;
		slot->dxgi_format = dst_fmt;
		slot->has_adapter_luid = getD3D11AdapterLuid(device_, &slot->adapter_luid);
		slot->tex_nt_handle = dup_tex_handle;
		slot->owner_keepalive = zc_state_;

		return wrapD3D11VkSharedFrame(src_frame, std::move(slot), aligned_dst_w, aligned_dst_h, is_hdr10, true, true);
	}

	if (!logged_zero_copy_mode_) {
		logged_zero_copy_mode_ = true;
		qCInfo(chiakiGui) << "RTX VSR: using CPU staging readback output"
		                  << aligned_dst_w << "x" << aligned_dst_h;
	}

	last_hr_ = video_context_->VideoProcessorBlt(vp_, output_view_, 0, 1, &stream);
	input_view->Release();
	if (FAILED(last_hr_)) {
		lockGuard(false);
		return nullptr;
	}

	context_->CopyResource(readback_staging_tex_, output_tex_);

	D3D11_MAPPED_SUBRESOURCE mapped = {};
	last_hr_ = context_->Map(readback_staging_tex_, 0, D3D11_MAP_READ, 0, &mapped);
	if (FAILED(last_hr_)) {
		lockGuard(false);
		return nullptr;
	}

	AVFrame *out_frame = av_frame_alloc();
	if (!out_frame) {
		context_->Unmap(readback_staging_tex_, 0);
		lockGuard(false);
		return nullptr;
	}

	out_frame->format = out_pix_fmt;
	out_frame->width = static_cast<int>(aligned_dst_w);
	out_frame->height = static_cast<int>(aligned_dst_h);
	if (av_frame_get_buffer(out_frame, 32) < 0) {
		av_frame_free(&out_frame);
		context_->Unmap(readback_staging_tex_, 0);
		lockGuard(false);
		return nullptr;
	}

	const uint8_t *src_bytes = static_cast<const uint8_t *>(mapped.pData);
	const size_t row_bytes = static_cast<size_t>(aligned_dst_w) * 4;
	for (uint32_t y = 0; y < aligned_dst_h; ++y)
		std::memcpy(out_frame->data[0] + y * out_frame->linesize[0], src_bytes + y * mapped.RowPitch, row_bytes);

	context_->Unmap(readback_staging_tex_, 0);
	lockGuard(false);

	av_frame_copy_props(out_frame, src_frame);
	out_frame->format = out_pix_fmt;
	out_frame->width = static_cast<int>(aligned_dst_w);
	out_frame->height = static_cast<int>(aligned_dst_h);
	out_frame->colorspace = AVCOL_SPC_RGB;
	out_frame->color_range = AVCOL_RANGE_JPEG;
	out_frame->color_primaries = is_hdr10 ? AVCOL_PRI_BT2020 : AVCOL_PRI_BT709;
	out_frame->color_trc = is_hdr10 ? AVCOL_TRC_SMPTE2084 : AVCOL_TRC_BT709;
	return out_frame;
}

#endif // Q_OS_WIN
