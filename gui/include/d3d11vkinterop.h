#ifndef CHIAKI_D3D11_VK_INTEROP_H
#define CHIAKI_D3D11_VK_INTEROP_H

#include <QtGlobal>

#ifdef Q_OS_WIN

#include <array>
#include <cstdint>
#include <memory>

#include <d3d11.h>
#include <d3d11_4.h>
#include <dxgi1_2.h>

#include <vulkan/vulkan.h>
#include <vulkan/vulkan_win32.h>

extern "C" {
#include <libavutil/frame.h>
#include <libplacebo/gpu.h>
#include <libplacebo/renderer.h>
#include <libplacebo/vulkan.h>
}

struct D3D11VkSharedSlot {
	~D3D11VkSharedSlot();

	uint64_t generation = 0;
	uint32_t slot_index = 0;
	uint32_t width = 0;
	uint32_t height = 0;
	DXGI_FORMAT dxgi_format = DXGI_FORMAT_UNKNOWN;
	LUID adapter_luid = {};
	bool has_adapter_luid = false;

	// Duplicated NT texture handle owned by this slot; closed when slot destructs
	HANDLE tex_nt_handle = nullptr;

	// Keeps producer D3D11 device/textures alive while any AVFrame holds this slot
	std::shared_ptr<void> owner_keepalive;
};

struct D3D11VkFramePayload {
	static constexpr uint32_t kMagic = 0x43484431u; // "CHD1"
	uint32_t magic = kMagic;
	std::shared_ptr<D3D11VkSharedSlot> slot;
	bool is_hdr10 = false;
	bool full_range = false;
};

AVFrame *wrapD3D11VkSharedFrame(const AVFrame *meta_src,
                                std::shared_ptr<D3D11VkSharedSlot> slot,
                                uint32_t width,
                                uint32_t height,
                                bool is_hdr10,
                                bool is_rgb,
                                bool full_range);

const D3D11VkFramePayload *extractD3D11VkFramePayload(const AVFrame *frame);

uint64_t nextD3D11VkGeneration();
bool getD3D11AdapterLuid(ID3D11Device *dev, LUID *out_luid);

class D3D11VkImporter
{
public:
	static constexpr size_t kMaxSlots = 4;

	D3D11VkImporter() = default;
	~D3D11VkImporter();

	D3D11VkImporter(const D3D11VkImporter &) = delete;
	D3D11VkImporter &operator=(const D3D11VkImporter &) = delete;

	bool initialize(pl_vulkan vk);
	void shutdown();

	bool isSupported() const { return supported_; }
	bool getVkDeviceLuid(uint8_t out_luid[8]) const;

	bool mapFrame(const AVFrame *av_frame, struct pl_frame *out_frame);
	void unmapFrame(const AVFrame *av_frame);
	void clearCache();

private:
	struct ImportedSlot {
		VkImage image = VK_NULL_HANDLE;
		VkDeviceMemory memory = VK_NULL_HANDLE;
		pl_tex tex = nullptr;
		uint32_t width = 0;
		uint32_t height = 0;
		DXGI_FORMAT dxgi_format = DXGI_FORMAT_UNKNOWN;
		bool held = true;
		std::shared_ptr<D3D11VkSharedSlot> source_slot;
	};

	bool ensureHoldSemaphore();
	bool importSlotTexture(ImportedSlot &dst, const D3D11VkSharedSlot &src);
	void destroySlot(ImportedSlot &slot);
	void destroyHoldSemaphore();

	pl_vulkan vk_ = nullptr;
	bool initialized_ = false;
	bool supported_ = false;
	bool logged_failure_ = false;
	bool logged_luid_mismatch_ = false;
	uint8_t vk_device_luid_[8] = {};
	bool has_vk_device_luid_ = false;

	uint64_t cached_generation_ = 0;
	VkSemaphore hold_sem_ = VK_NULL_HANDLE;
	uint64_t next_vk_release_val_ = 0;
	std::array<ImportedSlot, kMaxSlots> slots_{};

	PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr_ = nullptr;
	PFN_vkGetPhysicalDeviceImageFormatProperties2 vkGetPhysicalDeviceImageFormatProperties2_ = nullptr;
	PFN_vkGetMemoryWin32HandlePropertiesKHR vkGetMemoryWin32HandlePropertiesKHR_ = nullptr;
	PFN_vkCreateImage vkCreateImage_ = nullptr;
	PFN_vkDestroyImage vkDestroyImage_ = nullptr;
	PFN_vkGetImageMemoryRequirements vkGetImageMemoryRequirements_ = nullptr;
	PFN_vkAllocateMemory vkAllocateMemory_ = nullptr;
	PFN_vkFreeMemory vkFreeMemory_ = nullptr;
	PFN_vkBindImageMemory vkBindImageMemory_ = nullptr;
};

#endif // Q_OS_WIN

#endif // CHIAKI_D3D11_VK_INTEROP_H
