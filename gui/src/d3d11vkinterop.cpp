#include "d3d11vkinterop.h"

#ifdef Q_OS_WIN

#include <QLoggingCategory>
#include <algorithm>
#include <atomic>
#include <cstring>
#include <vector>

extern "C" {
#define PL_LIBAV_IMPLEMENTATION 0
#include <libavutil/buffer.h>
#include <libplacebo/utils/libav.h>
}

Q_DECLARE_LOGGING_CATEGORY(chiakiGui)

namespace {

void closeHandleSafe(HANDLE &h)
{
	if (h && h != INVALID_HANDLE_VALUE) {
		CloseHandle(h);
		h = nullptr;
	}
}

void payloadBufferDeleter(void * /*opaque*/, uint8_t *data)
{
	auto *payload = reinterpret_cast<D3D11VkFramePayload *>(data);
	delete payload;
}

bool vkExtensionEnabled(pl_vulkan vk, const char *ext_name)
{
	if (!vk || !vk->extensions || !ext_name)
		return false;
	for (int i = 0; i < vk->num_extensions; ++i) {
		if (vk->extensions[i] && std::strcmp(vk->extensions[i], ext_name) == 0)
			return true;
	}
	return false;
}

VkFormat dxgiToVkSinglePlaneFormat(DXGI_FORMAT fmt)
{
	switch (fmt) {
	case DXGI_FORMAT_B8G8R8A8_UNORM:
		return VK_FORMAT_B8G8R8A8_UNORM;
	case DXGI_FORMAT_R10G10B10A2_UNORM:
		return VK_FORMAT_A2B10G10R10_UNORM_PACK32;
	default:
		return VK_FORMAT_UNDEFINED;
	}
}

bool findMemoryTypeIndex(const VkPhysicalDeviceMemoryProperties &mem_props,
                         uint32_t type_bits,
                         VkMemoryPropertyFlags required_flags,
                         uint32_t *out_index)
{
	for (uint32_t i = 0; i < mem_props.memoryTypeCount; ++i) {
		if ((type_bits & (1u << i)) &&
		    (mem_props.memoryTypes[i].propertyFlags & required_flags) == required_flags) {
			*out_index = i;
			return true;
		}
	}
	for (uint32_t i = 0; i < mem_props.memoryTypeCount; ++i) {
		if (type_bits & (1u << i)) {
			*out_index = i;
			return true;
		}
	}
	return false;
}

} // namespace

D3D11VkSharedSlot::~D3D11VkSharedSlot()
{
	closeHandleSafe(tex_nt_handle);
}

uint64_t nextD3D11VkGeneration()
{
	static std::atomic<uint64_t> g_next_gen{1};
	return g_next_gen.fetch_add(1, std::memory_order_relaxed);
}

bool getD3D11AdapterLuid(ID3D11Device *dev, LUID *out_luid)
{
	if (!dev || !out_luid)
		return false;
	IDXGIDevice *dxgi_dev = nullptr;
	if (FAILED(dev->QueryInterface(IID_IDXGIDevice, reinterpret_cast<void **>(&dxgi_dev))) || !dxgi_dev)
		return false;
	IDXGIAdapter *adapter = nullptr;
	HRESULT hr = dxgi_dev->GetAdapter(&adapter);
	dxgi_dev->Release();
	if (FAILED(hr) || !adapter)
		return false;
	DXGI_ADAPTER_DESC desc = {};
	hr = adapter->GetDesc(&desc);
	adapter->Release();
	if (FAILED(hr))
		return false;
	*out_luid = desc.AdapterLuid;
	return true;
}

AVFrame *wrapD3D11VkSharedFrame(const AVFrame *meta_src,
                                std::shared_ptr<D3D11VkSharedSlot> slot,
                                uint32_t width,
                                uint32_t height,
                                bool is_hdr10,
                                bool is_rgb,
                                bool full_range)
{
	if (!slot || width == 0 || height == 0)
		return nullptr;

	AVFrame *out = av_frame_alloc();
	if (!out)
		return nullptr;

	if (meta_src)
		av_frame_copy_props(out, meta_src);

	auto *payload = new D3D11VkFramePayload();
	payload->magic = D3D11VkFramePayload::kMagic;
	payload->slot = std::move(slot);
	payload->is_hdr10 = is_hdr10;
	payload->full_range = full_range;

	out->buf[0] = av_buffer_create(
		reinterpret_cast<uint8_t *>(payload),
		sizeof(D3D11VkFramePayload),
		payloadBufferDeleter,
		nullptr,
		AV_BUFFER_FLAG_READONLY);
	if (!out->buf[0]) {
		delete payload;
		av_frame_free(&out);
		return nullptr;
	}

	out->data[0] = out->buf[0]->data;
	out->format = AV_PIX_FMT_D3D11;
	out->hw_frames_ctx = nullptr;
	out->width = static_cast<int>(width);
	out->height = static_cast<int>(height);

	if (is_rgb) {
		out->colorspace = AVCOL_SPC_RGB;
		out->color_range = AVCOL_RANGE_JPEG;
		out->color_primaries = is_hdr10 ? AVCOL_PRI_BT2020 : AVCOL_PRI_BT709;
		out->color_trc = is_hdr10 ? AVCOL_TRC_SMPTE2084 : AVCOL_TRC_BT709;
	} else {
		if (meta_src) {
			out->colorspace = meta_src->colorspace;
			out->color_range = meta_src->color_range;
			out->color_primaries = meta_src->color_primaries;
			out->color_trc = meta_src->color_trc;
			out->chroma_location = meta_src->chroma_location;
		}
		if (out->colorspace == AVCOL_SPC_UNSPECIFIED)
			out->colorspace = is_hdr10 ? AVCOL_SPC_BT2020_NCL : AVCOL_SPC_BT709;
		if (out->color_primaries == AVCOL_PRI_UNSPECIFIED)
			out->color_primaries = is_hdr10 ? AVCOL_PRI_BT2020 : AVCOL_PRI_BT709;
		if (out->color_trc == AVCOL_TRC_UNSPECIFIED)
			out->color_trc = is_hdr10 ? AVCOL_TRC_SMPTE2084 : AVCOL_TRC_BT709;
		if (out->color_range == AVCOL_RANGE_UNSPECIFIED)
			out->color_range = full_range ? AVCOL_RANGE_JPEG : AVCOL_RANGE_MPEG;
	}

	return out;
}

const D3D11VkFramePayload *extractD3D11VkFramePayload(const AVFrame *frame)
{
	if (!frame || frame->format != AV_PIX_FMT_D3D11 || frame->hw_frames_ctx != nullptr)
		return nullptr;
	if (!frame->buf[0] || frame->buf[0]->size != sizeof(D3D11VkFramePayload) || !frame->buf[0]->data)
		return nullptr;
	const auto *payload = reinterpret_cast<const D3D11VkFramePayload *>(frame->buf[0]->data);
	if (payload->magic != D3D11VkFramePayload::kMagic || !payload->slot)
		return nullptr;
	return payload;
}

D3D11VkImporter::~D3D11VkImporter()
{
	shutdown();
}

bool D3D11VkImporter::initialize(pl_vulkan vk)
{
	shutdown();
	if (!vk || !vk->gpu || !vk->device || !vk->instance || !vk->get_proc_addr)
		return false;

	vk_ = vk;
	initialized_ = true;

	if (!vkExtensionEnabled(vk, VK_KHR_EXTERNAL_MEMORY_WIN32_EXTENSION_NAME)) {
		qCInfo(chiakiGui) << "D3D11->Vulkan interop unavailable: VK_KHR_external_memory_win32 not enabled";
		return false;
	}

	vkGetDeviceProcAddr_ = reinterpret_cast<PFN_vkGetDeviceProcAddr>(
		vk->get_proc_addr(vk->instance, "vkGetDeviceProcAddr"));
	vkGetPhysicalDeviceImageFormatProperties2_ = reinterpret_cast<PFN_vkGetPhysicalDeviceImageFormatProperties2>(
		vk->get_proc_addr(vk->instance, "vkGetPhysicalDeviceImageFormatProperties2"));

	if (!vkGetDeviceProcAddr_) {
		qCWarning(chiakiGui) << "D3D11->Vulkan interop unavailable: missing vkGetDeviceProcAddr";
		return false;
	}

#define RESOLVE_DEV(fn) \
	fn##_ = reinterpret_cast<PFN_##fn>(vkGetDeviceProcAddr_(vk->device, #fn)); \
	if (!fn##_) { \
		qCWarning(chiakiGui) << "D3D11->Vulkan interop unavailable: missing" << #fn; \
		return false; \
	}

	RESOLVE_DEV(vkGetMemoryWin32HandlePropertiesKHR)
	RESOLVE_DEV(vkCreateImage)
	RESOLVE_DEV(vkDestroyImage)
	RESOLVE_DEV(vkGetImageMemoryRequirements)
	RESOLVE_DEV(vkAllocateMemory)
	RESOLVE_DEV(vkFreeMemory)
	RESOLVE_DEV(vkBindImageMemory)
#undef RESOLVE_DEV

	has_vk_device_luid_ = false;
	std::memset(vk_device_luid_, 0, sizeof(vk_device_luid_));
	auto pfnGetProps2 = reinterpret_cast<PFN_vkGetPhysicalDeviceProperties2>(
		vk->get_proc_addr(vk->instance, "vkGetPhysicalDeviceProperties2"));
	if (pfnGetProps2) {
		VkPhysicalDeviceIDProperties id_props = {};
		id_props.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ID_PROPERTIES;
		VkPhysicalDeviceProperties2 props2 = {};
		props2.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2;
		props2.pNext = &id_props;
		pfnGetProps2(vk->phys_device, &props2);
		if (id_props.deviceLUIDValid) {
			std::memcpy(vk_device_luid_, id_props.deviceLUID, sizeof(vk_device_luid_));
			has_vk_device_luid_ = true;
		}
	}

	supported_ = true;
	qCInfo(chiakiGui) << "D3D11->Vulkan zero-copy Win32 interop initialized";
	return true;
}

bool D3D11VkImporter::getVkDeviceLuid(uint8_t out_luid[8]) const
{
	if (!has_vk_device_luid_ || !out_luid)
		return false;
	std::memcpy(out_luid, vk_device_luid_, 8);
	return true;
}

void D3D11VkImporter::shutdown()
{
	clearCache();
	vk_ = nullptr;
	initialized_ = false;
	supported_ = false;
	has_vk_device_luid_ = false;
	logged_failure_ = false;
	logged_luid_mismatch_ = false;
}

void D3D11VkImporter::destroyHoldSemaphore()
{
	if (vk_ && vk_->gpu && hold_sem_ != VK_NULL_HANDLE)
		pl_vulkan_sem_destroy(vk_->gpu, &hold_sem_);
	hold_sem_ = VK_NULL_HANDLE;
	next_vk_release_val_ = 0;
}

void D3D11VkImporter::destroySlot(ImportedSlot &slot)
{
	if (slot.tex && vk_ && vk_->gpu) {
		if (!slot.held && hold_sem_ != VK_NULL_HANDLE) {
			struct pl_vulkan_hold_params hold_p = {};
			hold_p.tex = slot.tex;
			hold_p.layout = VK_IMAGE_LAYOUT_GENERAL;
			hold_p.qf = VK_QUEUE_FAMILY_IGNORED;
			hold_p.semaphore = { hold_sem_, ++next_vk_release_val_ };
			pl_vulkan_hold_ex(vk_->gpu, &hold_p);
			slot.held = true;
		}
		pl_gpu_finish(vk_->gpu);
		pl_tex_destroy(vk_->gpu, &slot.tex);
	}
	if (vk_ && vk_->device) {
		if (slot.image != VK_NULL_HANDLE && vkDestroyImage_)
			vkDestroyImage_(vk_->device, slot.image, nullptr);
		if (slot.memory != VK_NULL_HANDLE && vkFreeMemory_)
			vkFreeMemory_(vk_->device, slot.memory, nullptr);
	}
	slot.image = VK_NULL_HANDLE;
	slot.memory = VK_NULL_HANDLE;
	slot.tex = nullptr;
	slot.width = 0;
	slot.height = 0;
	slot.dxgi_format = DXGI_FORMAT_UNKNOWN;
	slot.held = true;
	slot.source_slot.reset();
}

void D3D11VkImporter::clearCache()
{
	bool any_unheld = false;
	for (const auto &s : slots_) {
		if (s.tex && !s.held) {
			any_unheld = true;
			break;
		}
	}
	if (any_unheld && vk_ && vk_->gpu)
		pl_gpu_finish(vk_->gpu);

	for (auto &s : slots_)
		destroySlot(s);
	destroyHoldSemaphore();
	cached_generation_ = 0;
}

bool D3D11VkImporter::ensureHoldSemaphore()
{
	if (!vk_ || !vk_->gpu)
		return false;
	if (hold_sem_ != VK_NULL_HANDLE)
		return true;

	struct pl_vulkan_sem_params sem_p = {};
	sem_p.type = VK_SEMAPHORE_TYPE_TIMELINE;
	sem_p.initial_value = 0;
	sem_p.export_handle = static_cast<enum pl_handle_type>(0);
	hold_sem_ = pl_vulkan_sem_create(vk_->gpu, &sem_p);
	return hold_sem_ != VK_NULL_HANDLE;
}

bool D3D11VkImporter::importSlotTexture(ImportedSlot &dst, const D3D11VkSharedSlot &src)
{
	const VkFormat vk_fmt = dxgiToVkSinglePlaneFormat(src.dxgi_format);
	if (vk_fmt == VK_FORMAT_UNDEFINED || !src.tex_nt_handle)
		return false;

	VkImageUsageFlags usage = VK_IMAGE_USAGE_SAMPLED_BIT | VK_IMAGE_USAGE_TRANSFER_SRC_BIT;

	if (vkGetPhysicalDeviceImageFormatProperties2_) {
		auto probeFormat = [&](VkImageUsageFlags test_usage) -> bool {
			VkPhysicalDeviceExternalImageFormatInfo ext_info = {};
			ext_info.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_IMAGE_FORMAT_INFO;
			ext_info.handleType = VK_EXTERNAL_MEMORY_HANDLE_TYPE_D3D11_TEXTURE_BIT;

			VkPhysicalDeviceImageFormatInfo2 fmt_info = {};
			fmt_info.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_FORMAT_INFO_2;
			fmt_info.pNext = &ext_info;
			fmt_info.format = vk_fmt;
			fmt_info.type = VK_IMAGE_TYPE_2D;
			fmt_info.tiling = VK_IMAGE_TILING_OPTIMAL;
			fmt_info.usage = test_usage;

			VkExternalImageFormatProperties ext_props = {};
			ext_props.sType = VK_STRUCTURE_TYPE_EXTERNAL_IMAGE_FORMAT_PROPERTIES;

			VkImageFormatProperties2 props2 = {};
			props2.sType = VK_STRUCTURE_TYPE_IMAGE_FORMAT_PROPERTIES_2;
			props2.pNext = &ext_props;

			if (vkGetPhysicalDeviceImageFormatProperties2_(vk_->phys_device, &fmt_info, &props2) != VK_SUCCESS)
				return false;
			return (ext_props.externalMemoryProperties.externalMemoryFeatures &
			        VK_EXTERNAL_MEMORY_FEATURE_IMPORTABLE_BIT) != 0;
		};

		if (!probeFormat(usage)) {
			usage = VK_IMAGE_USAGE_SAMPLED_BIT;
			if (!probeFormat(usage))
				return false;
		}
	}

	std::vector<uint32_t> qfs;
	auto addQf = [&](uint32_t idx) {
		if (idx != VK_QUEUE_FAMILY_IGNORED &&
		    std::find(qfs.begin(), qfs.end(), idx) == qfs.end()) {
			qfs.push_back(idx);
		}
	};
	if (vk_->queue_graphics.count > 0)
		addQf(vk_->queue_graphics.index);
	if (vk_->queue_compute.count > 0)
		addQf(vk_->queue_compute.index);
	if (vk_->queue_transfer.count > 0)
		addQf(vk_->queue_transfer.index);

	VkExternalMemoryImageCreateInfo ext_img_info = {};
	ext_img_info.sType = VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO;
	ext_img_info.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_D3D11_TEXTURE_BIT;

	VkImageCreateInfo img_info = {};
	img_info.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO;
	img_info.pNext = &ext_img_info;
	img_info.imageType = VK_IMAGE_TYPE_2D;
	img_info.format = vk_fmt;
	img_info.extent = { src.width, src.height, 1 };
	img_info.mipLevels = 1;
	img_info.arrayLayers = 1;
	img_info.samples = VK_SAMPLE_COUNT_1_BIT;
	img_info.tiling = VK_IMAGE_TILING_OPTIMAL;
	img_info.usage = usage;
	if (qfs.size() > 1) {
		img_info.sharingMode = VK_SHARING_MODE_CONCURRENT;
		img_info.queueFamilyIndexCount = static_cast<uint32_t>(qfs.size());
		img_info.pQueueFamilyIndices = qfs.data();
	} else {
		img_info.sharingMode = VK_SHARING_MODE_EXCLUSIVE;
	}
	img_info.initialLayout = VK_IMAGE_LAYOUT_UNDEFINED;

	VkImage img = VK_NULL_HANDLE;
	if (vkCreateImage_(vk_->device, &img_info, nullptr, &img) != VK_SUCCESS || img == VK_NULL_HANDLE)
		return false;

	VkMemoryRequirements mem_reqs = {};
	vkGetImageMemoryRequirements_(vk_->device, img, &mem_reqs);

	VkMemoryWin32HandlePropertiesKHR handle_props = {};
	handle_props.sType = VK_STRUCTURE_TYPE_MEMORY_WIN32_HANDLE_PROPERTIES_KHR;
	if (vkGetMemoryWin32HandlePropertiesKHR_(
			vk_->device,
			VK_EXTERNAL_MEMORY_HANDLE_TYPE_D3D11_TEXTURE_BIT,
			src.tex_nt_handle,
			&handle_props) != VK_SUCCESS) {
		vkDestroyImage_(vk_->device, img, nullptr);
		return false;
	}

	auto pfnGetMemProps = reinterpret_cast<PFN_vkGetPhysicalDeviceMemoryProperties>(
		vk_->get_proc_addr(vk_->instance, "vkGetPhysicalDeviceMemoryProperties"));
	if (!pfnGetMemProps) {
		vkDestroyImage_(vk_->device, img, nullptr);
		return false;
	}
	VkPhysicalDeviceMemoryProperties phys_mem_props = {};
	pfnGetMemProps(vk_->phys_device, &phys_mem_props);

	uint32_t mem_type_idx = 0;
	const uint32_t combined_bits = mem_reqs.memoryTypeBits & handle_props.memoryTypeBits;
	if (!findMemoryTypeIndex(phys_mem_props, combined_bits, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT, &mem_type_idx)) {
		vkDestroyImage_(vk_->device, img, nullptr);
		return false;
	}

	VkMemoryDedicatedAllocateInfo ded_info = {};
	ded_info.sType = VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO;
	ded_info.image = img;

	VkImportMemoryWin32HandleInfoKHR imp_mem = {};
	imp_mem.sType = VK_STRUCTURE_TYPE_IMPORT_MEMORY_WIN32_HANDLE_INFO_KHR;
	imp_mem.pNext = &ded_info;
	imp_mem.handleType = VK_EXTERNAL_MEMORY_HANDLE_TYPE_D3D11_TEXTURE_BIT;
	imp_mem.handle = src.tex_nt_handle;

	VkMemoryAllocateInfo alloc_info = {};
	alloc_info.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO;
	alloc_info.pNext = &imp_mem;
	alloc_info.allocationSize = mem_reqs.size;
	alloc_info.memoryTypeIndex = mem_type_idx;

	VkDeviceMemory mem = VK_NULL_HANDLE;
	if (vkAllocateMemory_(vk_->device, &alloc_info, nullptr, &mem) != VK_SUCCESS || mem == VK_NULL_HANDLE) {
		vkDestroyImage_(vk_->device, img, nullptr);
		return false;
	}

	if (vkBindImageMemory_(vk_->device, img, mem, 0) != VK_SUCCESS) {
		vkFreeMemory_(vk_->device, mem, nullptr);
		vkDestroyImage_(vk_->device, img, nullptr);
		return false;
	}

	struct pl_vulkan_wrap_params wrap_p = {};
	wrap_p.image = img;
	wrap_p.width = static_cast<int>(src.width);
	wrap_p.height = static_cast<int>(src.height);
	wrap_p.format = vk_fmt;
	wrap_p.usage = usage;
	wrap_p.debug_tag = PL_DEBUG_TAG;
	pl_tex tex = pl_vulkan_wrap(vk_->gpu, &wrap_p);
	if (!tex) {
		vkFreeMemory_(vk_->device, mem, nullptr);
		vkDestroyImage_(vk_->device, img, nullptr);
		return false;
	}

	dst.image = img;
	dst.memory = mem;
	dst.tex = tex;
	dst.width = src.width;
	dst.height = src.height;
	dst.dxgi_format = src.dxgi_format;
	dst.held = true;
	return true;
}

bool D3D11VkImporter::mapFrame(const AVFrame *av_frame, struct pl_frame *out_frame)
{
	if (!supported_ || !vk_ || !vk_->gpu || !out_frame || pl_gpu_is_failed(vk_->gpu))
		return false;

	const D3D11VkFramePayload *payload = extractD3D11VkFramePayload(av_frame);
	if (!payload || !payload->slot)
		return false;

	const D3D11VkSharedSlot &src = *payload->slot;
	if (src.slot_index >= kMaxSlots || src.width == 0 || src.height == 0)
		return false;

	if (dxgiToVkSinglePlaneFormat(src.dxgi_format) == VK_FORMAT_UNDEFINED)
		return false;

	if (has_vk_device_luid_ && src.has_adapter_luid &&
	    std::memcmp(&src.adapter_luid, vk_device_luid_, 8) != 0) {
		if (!logged_luid_mismatch_) {
			logged_luid_mismatch_ = true;
			qCInfo(chiakiGui) << "D3D11->Vulkan interop: adapter LUID mismatch, falling back to CPU transfer";
		}
		return false;
	}

	if (cached_generation_ != src.generation) {
		clearCache();
		cached_generation_ = src.generation;
	}

	if (!ensureHoldSemaphore()) {
		if (!logged_failure_) {
			logged_failure_ = true;
			qCWarning(chiakiGui) << "D3D11->Vulkan interop: failed to create hold semaphore";
		}
		return false;
	}

	ImportedSlot &slot = slots_[src.slot_index];
	if (!slot.tex || slot.width != src.width || slot.height != src.height ||
	    slot.dxgi_format != src.dxgi_format) {
		destroySlot(slot);
		if (!importSlotTexture(slot, src)) {
			if (!logged_failure_) {
				logged_failure_ = true;
				qCWarning(chiakiGui) << "D3D11->Vulkan interop: failed to import shared D3D11 texture format"
				                     << static_cast<int>(src.dxgi_format);
			}
			return false;
		}
	}

	slot.source_slot = payload->slot;

	if (slot.held) {
		struct pl_vulkan_release_params rel_p = {};
		rel_p.tex = slot.tex;
		rel_p.layout = VK_IMAGE_LAYOUT_GENERAL;
		rel_p.qf = VK_QUEUE_FAMILY_IGNORED;
		pl_vulkan_release_ex(vk_->gpu, &rel_p);
		slot.held = false;
	}

	*out_frame = {};
	out_frame->crop = { 0.0f, 0.0f, static_cast<float>(src.width), static_cast<float>(src.height) };
	pl_color_space_from_avframe(&out_frame->color, av_frame);

	const pl_fmt tex_fmt = slot.tex->params.format;
	out_frame->num_planes = 1;
	out_frame->planes[0].texture = slot.tex;
	out_frame->planes[0].components = tex_fmt ? tex_fmt->num_components : 4;
	for (int c = 0; c < 4; ++c) {
		if (tex_fmt && c < tex_fmt->num_components && tex_fmt->sample_order[c] != PL_CHANNEL_A)
			out_frame->planes[0].component_mapping[c] = tex_fmt->sample_order[c];
		else
			out_frame->planes[0].component_mapping[c] = PL_CHANNEL_NONE;
	}
	out_frame->repr = pl_color_repr_rgb;
	out_frame->repr.alpha = PL_ALPHA_NONE;
	if (src.dxgi_format == DXGI_FORMAT_R10G10B10A2_UNORM) {
		out_frame->repr.bits.color_depth = 10;
		out_frame->repr.bits.sample_depth = 10;
	} else {
		out_frame->repr.bits.color_depth = 8;
		out_frame->repr.bits.sample_depth = 8;
	}

	return true;
}

void D3D11VkImporter::unmapFrame(const AVFrame *av_frame)
{
	if (!vk_ || !vk_->gpu)
		return;

	const D3D11VkFramePayload *payload = extractD3D11VkFramePayload(av_frame);
	if (!payload || !payload->slot)
		return;

	const D3D11VkSharedSlot &src = *payload->slot;
	if (src.generation != cached_generation_ || src.slot_index >= kMaxSlots)
		return;

	ImportedSlot &slot = slots_[src.slot_index];
	if (slot.tex && !slot.held && hold_sem_ != VK_NULL_HANDLE) {
		struct pl_vulkan_hold_params hold_p = {};
		hold_p.tex = slot.tex;
		hold_p.layout = VK_IMAGE_LAYOUT_GENERAL;
		hold_p.qf = VK_QUEUE_FAMILY_IGNORED;
		hold_p.semaphore = { hold_sem_, ++next_vk_release_val_ };
		if (pl_vulkan_hold_ex(vk_->gpu, &hold_p))
			slot.held = true;
	}
	slot.source_slot.reset();
}

#endif // Q_OS_WIN
