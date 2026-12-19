#include "autooptimizetest.h"

#include <QElapsedTimer>
#include <QHostAddress>
#include <QHostInfo>
#include <QSettings>
#include <QSysInfo>
#include <QTcpSocket>
#include <QThread>
#include <QtGlobal>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <vector>

extern "C" {
#include <libavcodec/avcodec.h>
#include <libavutil/hwcontext.h>
}

#ifdef Q_OS_WINDOWS
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <iphlpapi.h>
#include <icmpapi.h>
#include <d3d11.h>
#include <dxgi.h>
#include "rtxvsrprocessor.h"
#endif

namespace {

bool cancelled(std::atomic<bool> *cancelFlag)
{
    return cancelFlag && cancelFlag->load(std::memory_order_relaxed);
}

void report(const AutoOptimizeProgressFn &progress, const QString &step, int percent)
{
    if (progress)
        progress(step, percent);
}

bool codecSupportsHwDevice(enum AVCodecID codec_id, AVHWDeviceType type)
{
    const AVCodec *codec = avcodec_find_decoder(codec_id);
    if (!codec)
        return false;
    for (int i = 0;; ++i) {
        const AVCodecHWConfig *config = avcodec_get_hw_config(codec, i);
        if (!config)
            return false;
        if ((config->methods & AV_CODEC_HW_CONFIG_METHOD_HW_DEVICE_CTX) && config->device_type == type)
            return true;
    }
}

AutoOptimizeDecoderResult probeHwDecoder(const QString &name)
{
    AutoOptimizeDecoderResult out;
    out.name = name;
    const QByteArray utf8 = name.toUtf8();
    const AVHWDeviceType type = av_hwdevice_find_type_by_name(utf8.constData());
    if (type == AV_HWDEVICE_TYPE_NONE) {
        out.detail = QStringLiteral("not compiled in");
        return out;
    }
    if (!codecSupportsHwDevice(AV_CODEC_ID_H264, type) || !codecSupportsHwDevice(AV_CODEC_ID_HEVC, type)) {
        out.detail = QStringLiteral("H.264/H.265 hwconfig missing");
        return out;
    }

    QElapsedTimer timer;
    timer.start();
    AVBufferRef *hw = nullptr;
    const int err = av_hwdevice_ctx_create(&hw, type, nullptr, nullptr, 0);
    out.initMs = timer.nsecsElapsed() / 1.0e6;
    if (hw)
        av_buffer_unref(&hw);
    out.ok = err >= 0;
    out.detail = out.ok
        ? QStringLiteral("opened in %1 ms").arg(out.initMs, 0, 'f', 1)
        : QStringLiteral("device create failed (%1)").arg(err);
    return out;
}

void detectCpu(AutoOptimizeProbeResult *result)
{
    result->cpuThreads = qMax(1, QThread::idealThreadCount());
#ifdef Q_OS_WINDOWS
    QSettings reg(QStringLiteral("HKEY_LOCAL_MACHINE\\HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0"),
                  QSettings::NativeFormat);
    result->cpuName = reg.value(QStringLiteral("ProcessorNameString")).toString().simplified();
#endif
    if (result->cpuName.isEmpty())
        result->cpuName = QSysInfo::currentCpuArchitecture();
}

void benchCpuConvert(AutoOptimizeProbeResult *result)
{
    constexpr int kW = 1920;
    constexpr int kH = 1080;
    constexpr int kFrames = 8;
    std::vector<uint8_t> nv12(static_cast<size_t>(kW * kH * 3 / 2), 16);
    std::vector<uint8_t> bgra(static_cast<size_t>(kW * kH * 4), 0);

    QElapsedTimer timer;
    timer.start();
    for (int f = 0; f < kFrames; ++f) {
        const uint8_t *yPlane = nv12.data();
        const uint8_t *uvPlane = nv12.data() + kW * kH;
        for (int y = 0; y < kH; ++y) {
            uint8_t *dst = bgra.data() + static_cast<size_t>(y) * kW * 4;
            const uint8_t *yRow = yPlane + y * kW;
            const uint8_t *uvRow = uvPlane + (y / 2) * kW;
            for (int x = 0; x < kW; ++x) {
                const int Y = yRow[x];
                const int U = uvRow[(x & ~1)] - 128;
                const int V = uvRow[(x & ~1) + 1] - 128;
                dst[x * 4 + 0] = static_cast<uint8_t>(qBound(0, Y + ((454 * V) >> 8), 255));
                dst[x * 4 + 1] = static_cast<uint8_t>(qBound(0, Y - ((88 * U + 183 * V) >> 8), 255));
                dst[x * 4 + 2] = static_cast<uint8_t>(qBound(0, Y + ((359 * U) >> 8), 255));
                dst[x * 4 + 3] = 255;
            }
        }
        nv12[static_cast<size_t>(f) % nv12.size()] = static_cast<uint8_t>(f + 16);
    }
    result->cpuConvertMs = (timer.nsecsElapsed() / 1.0e6) / kFrames;
    result->cpuFastEnough = result->cpuConvertMs <= 12.0 && result->cpuThreads >= 4;
}

bool isPrivateLanAddress(const QString &addr)
{
    const QString trimmed = addr.trimmed().toLower();
    if (trimmed.isEmpty())
        return false;
    if (trimmed == QStringLiteral("localhost") || trimmed.startsWith(QStringLiteral("127."))
        || trimmed.startsWith(QStringLiteral("10.")) || trimmed.startsWith(QStringLiteral("192.168.")))
        return true;
    if (trimmed.startsWith(QStringLiteral("172."))) {
        const QStringList parts = trimmed.split(QLatin1Char('.'));
        if (parts.size() == 4) {
            bool ok = false;
            const int second = parts[1].toInt(&ok);
            if (ok && second >= 16 && second <= 31)
                return true;
        }
    }
    if (trimmed.startsWith(QStringLiteral("fe80:")) || trimmed.startsWith(QStringLiteral("fc"))
        || trimmed.startsWith(QStringLiteral("fd")))
        return true;
    return false;
}

void detectAdapter(AutoOptimizeProbeResult *result, const QString &hostAddr, bool forceRemote)
{
    result->isRemote = forceRemote || (!hostAddr.isEmpty() && !isPrivateLanAddress(hostAddr));
    result->adapterLabel = result->isRemote ? QStringLiteral("Remote PSN") : QStringLiteral("LAN Direct");

#ifdef Q_OS_WINDOWS
    HMODULE iphlp = LoadLibraryW(L"iphlpapi.dll");
    if (!iphlp)
        return;

    using FnGetBestInterface = DWORD(WINAPI *)(IPAddr, PDWORD);
    using FnGetAdaptersAddresses = ULONG(WINAPI *)(ULONG, ULONG, PVOID, PIP_ADAPTER_ADDRESSES, PULONG);
    auto fnGetBestInterface = reinterpret_cast<FnGetBestInterface>(GetProcAddress(iphlp, "GetBestInterface"));
    auto fnGetAdaptersAddresses = reinterpret_cast<FnGetAdaptersAddresses>(GetProcAddress(iphlp, "GetAdaptersAddresses"));

    DWORD bestIfIndex = 0;
    if (fnGetBestInterface) {
        IN_ADDR destAddr{};
        const QByteArray targetUtf8 = (!result->isRemote && !hostAddr.isEmpty())
            ? hostAddr.toUtf8()
            : QByteArrayLiteral("8.8.8.8");
        if (inet_pton(AF_INET, targetUtf8.constData(), &destAddr) != 1)
            inet_pton(AF_INET, "8.8.8.8", &destAddr);
        if (fnGetBestInterface(destAddr.S_un.S_addr, &bestIfIndex) != NO_ERROR)
            bestIfIndex = 0;
    }

    if (fnGetAdaptersAddresses) {
        ULONG bufLen = 16 * 1024;
        QByteArray buffer(static_cast<int>(bufLen), '\0');
        auto *addrs = reinterpret_cast<PIP_ADAPTER_ADDRESSES>(buffer.data());
        ULONG flags = GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER;
        ULONG res = fnGetAdaptersAddresses(AF_INET, flags, nullptr, addrs, &bufLen);
        if (res == ERROR_BUFFER_OVERFLOW) {
            buffer.resize(static_cast<int>(bufLen));
            addrs = reinterpret_cast<PIP_ADAPTER_ADDRESSES>(buffer.data());
            res = fnGetAdaptersAddresses(AF_INET, flags, nullptr, addrs, &bufLen);
        }
        if (res == NO_ERROR) {
            PIP_ADAPTER_ADDRESSES matched = nullptr;
            for (PIP_ADAPTER_ADDRESSES cur = addrs; cur; cur = cur->Next) {
                if (cur->OperStatus != IfOperStatusUp)
                    continue;
                if (bestIfIndex != 0 && cur->IfIndex == bestIfIndex) {
                    matched = cur;
                    break;
                }
                if (!matched && cur->IfType != IF_TYPE_SOFTWARE_LOOPBACK)
                    matched = cur;
            }
            if (matched) {
                const QString friendly = QString::fromWCharArray(matched->FriendlyName);
                const QString desc = QString::fromWCharArray(matched->Description);
                const bool looksWireless = matched->IfType == IF_TYPE_IEEE80211
                    || friendly.contains(QStringLiteral("wi-fi"), Qt::CaseInsensitive)
                    || friendly.contains(QStringLiteral("wifi"), Qt::CaseInsensitive)
                    || desc.contains(QStringLiteral("wireless"), Qt::CaseInsensitive)
                    || desc.contains(QStringLiteral("wi-fi"), Qt::CaseInsensitive);
                result->isWifi = looksWireless;
                result->isWired = !looksWireless;
                if (matched->TransmitLinkSpeed > 0 && matched->TransmitLinkSpeed < ~0ULL)
                    result->linkSpeedMbps = static_cast<int>(matched->TransmitLinkSpeed / 1000000ULL);
                const QString kind = result->isWifi ? QStringLiteral("Wi-Fi") : QStringLiteral("Ethernet");
                if (result->linkSpeedMbps >= 1000) {
                    const double gbps = result->linkSpeedMbps / 1000.0;
                    result->adapterLabel = QStringLiteral("%1 (%2 Gbps)")
                        .arg(kind)
                        .arg(gbps, 0, 'f', gbps == qRound(gbps) ? 0 : 1);
                } else if (result->linkSpeedMbps > 0) {
                    result->adapterLabel = QStringLiteral("%1 (%2 Mbps)").arg(kind).arg(result->linkSpeedMbps);
                } else {
                    result->adapterLabel = kind;
                }
            }
        }
    }
    FreeLibrary(iphlp);
#endif
}

QString resolveIpv4(const QString &host)
{
    const QString trimmed = host.trimmed();
    if (trimmed.isEmpty())
        return {};
    QHostAddress direct(trimmed);
    if (direct.protocol() == QAbstractSocket::IPv4Protocol)
        return direct.toString();
    const QHostInfo info = QHostInfo::fromName(trimmed);
    for (const QHostAddress &addr : info.addresses()) {
        if (addr.protocol() == QAbstractSocket::IPv4Protocol)
            return addr.toString();
    }
    return {};
}

double medianOf(std::vector<double> values)
{
    if (values.empty())
        return 0.0;
    std::sort(values.begin(), values.end());
    const size_t mid = values.size() / 2;
    if (values.size() % 2 == 0)
        return (values[mid - 1] + values[mid]) * 0.5;
    return values[mid];
}

#ifdef Q_OS_WINDOWS
bool pingIcmp(const QString &ipv4, int samples, double timeoutMs,
              double *medianMs, double *jitterMs, double *lossPercent)
{
    IN_ADDR dest{};
    if (inet_pton(AF_INET, ipv4.toUtf8().constData(), &dest) != 1)
        return false;

    HANDLE icmp = IcmpCreateFile();
    if (icmp == INVALID_HANDLE_VALUE)
        return false;

    char payload[32];
    memset(payload, 'C', sizeof(payload));
    const DWORD replySize = sizeof(ICMP_ECHO_REPLY) + sizeof(payload) + 8;
    QByteArray reply(static_cast<int>(replySize), '\0');

    std::vector<double> rtts;
    int lost = 0;
    for (int i = 0; i < samples; ++i) {
        const DWORD n = IcmpSendEcho(icmp, dest.S_un.S_addr, payload, sizeof(payload),
                                     nullptr, reply.data(), replySize, static_cast<DWORD>(timeoutMs));
        if (n == 0) {
            ++lost;
            continue;
        }
        auto *echo = reinterpret_cast<ICMP_ECHO_REPLY *>(reply.data());
        if (echo->Status != IP_SUCCESS) {
            ++lost;
            continue;
        }
        rtts.push_back(static_cast<double>(echo->RoundTripTime));
    }
    IcmpCloseHandle(icmp);

    *lossPercent = samples > 0 ? (100.0 * lost / samples) : 100.0;
    if (rtts.empty())
        return false;
    *medianMs = medianOf(rtts);
    double acc = 0.0;
    for (double v : rtts)
        acc += std::fabs(v - *medianMs);
    *jitterMs = acc / rtts.size();
    return true;
}
#endif

bool pingTcp(const QString &host, quint16 port, int samples, int timeoutMs,
             double *medianMs, double *jitterMs, double *lossPercent)
{
    std::vector<double> rtts;
    int lost = 0;
    for (int i = 0; i < samples; ++i) {
        QTcpSocket sock;
        QElapsedTimer timer;
        timer.start();
        sock.connectToHost(host, port);
        if (!sock.waitForConnected(timeoutMs)) {
            ++lost;
            sock.abort();
            continue;
        }
        rtts.push_back(timer.nsecsElapsed() / 1.0e6);
        sock.abort();
    }
    *lossPercent = samples > 0 ? (100.0 * lost / samples) : 100.0;
    if (rtts.empty())
        return false;
    *medianMs = medianOf(rtts);
    double acc = 0.0;
    for (double v : rtts)
        acc += std::fabs(v - *medianMs);
    *jitterMs = acc / rtts.size();
    return true;
}

void probeNetworkPath(AutoOptimizeProbeResult *result, const AutoOptimizeProbeRequest &request,
                      std::atomic<bool> *cancelFlag)
{
    QString target = request.hostAddr;
    if (result->isRemote || target.trimmed().isEmpty())
        target = QStringLiteral("8.8.8.8");
    result->pingTarget = target;
    result->pingAttempted = true;

    const QString ipv4 = resolveIpv4(target);
    if (ipv4.isEmpty()) {
        result->pingDetail = QStringLiteral("could not resolve %1").arg(target);
        return;
    }
    result->pingTarget = ipv4;

    if (cancelled(cancelFlag))
        return;

    bool ok = false;
#ifdef Q_OS_WINDOWS
    ok = pingIcmp(ipv4, 8, 400.0, &result->pingMedianMs, &result->pingJitterMs, &result->pingLossPercent);
    if (ok) {
        result->pingReachable = result->pingLossPercent < 100.0;
        result->pingDetail = QStringLiteral("ICMP %1 ms · jitter %2 ms · loss %3%")
            .arg(result->pingMedianMs, 0, 'f', 1)
            .arg(result->pingJitterMs, 0, 'f', 1)
            .arg(result->pingLossPercent, 0, 'f', 0);
        return;
    }
#endif
    if (!result->isRemote) {
        ok = pingTcp(ipv4, 9295, 4, 350, &result->pingMedianMs, &result->pingJitterMs, &result->pingLossPercent);
        if (ok) {
            result->pingReachable = true;
            result->pingDetail = QStringLiteral("TCP 9295 %1 ms · jitter %2 ms · loss %3%")
                .arg(result->pingMedianMs, 0, 'f', 1)
                .arg(result->pingJitterMs, 0, 'f', 1)
                .arg(result->pingLossPercent, 0, 'f', 0);
            return;
        }
    }
    result->pingReachable = false;
    result->pingLossPercent = 100.0;
    result->pingDetail = QStringLiteral("%1 did not answer ping").arg(ipv4);
}

#ifdef Q_OS_WINDOWS
template <typename T>
void safeRelease(T *&ptr)
{
    if (ptr) {
        ptr->Release();
        ptr = nullptr;
    }
}

void probeGpuAdapter(AutoOptimizeProbeResult *result)
{
    IDXGIFactory1 *factory = nullptr;
    if (FAILED(CreateDXGIFactory1(__uuidof(IDXGIFactory1), reinterpret_cast<void **>(&factory))) || !factory)
        return;

    IDXGIAdapter1 *best = nullptr;
    DXGI_ADAPTER_DESC1 bestDesc{};
    for (UINT i = 0;; ++i) {
        IDXGIAdapter1 *adapter = nullptr;
        if (factory->EnumAdapters1(i, &adapter) == DXGI_ERROR_NOT_FOUND)
            break;
        DXGI_ADAPTER_DESC1 desc{};
        adapter->GetDesc1(&desc);
        const bool software = (desc.Flags & DXGI_ADAPTER_FLAG_SOFTWARE) != 0;
        if (!software && (!best || desc.DedicatedVideoMemory > bestDesc.DedicatedVideoMemory)) {
            safeRelease(best);
            best = adapter;
            bestDesc = desc;
        } else {
            adapter->Release();
        }
    }
    factory->Release();
    if (!best)
        return;

    result->gpuName = QString::fromWCharArray(bestDesc.Description).trimmed();
    result->dedicatedVramBytes = bestDesc.DedicatedVideoMemory;
    result->nvidia = bestDesc.VendorId == 0x10DE;
    result->amd = bestDesc.VendorId == 0x1002;
    result->dedicatedGpu = result->dedicatedVramBytes >= (512ull * 1024ull * 1024ull)
        && (result->nvidia || result->amd || bestDesc.VendorId == 0x8086);
    best->Release();
}

void probeRtxVsr(AutoOptimizeProbeResult *result)
{
    if (!result->nvidia)
        return;
    RtxVsrProcessor probe;
    result->rtxVsrAvailable = probe.initialize();
    probe.shutdown();
}

void benchGpuScale(AutoOptimizeProbeResult *result)
{
    ID3D11Device *device = nullptr;
    ID3D11DeviceContext *context = nullptr;
    D3D_FEATURE_LEVEL level = D3D_FEATURE_LEVEL_11_0;
    const UINT flags = D3D11_CREATE_DEVICE_BGRA_SUPPORT | D3D11_CREATE_DEVICE_VIDEO_SUPPORT;
    HRESULT hr = D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, flags,
                                   nullptr, 0, D3D11_SDK_VERSION, &device, &level, &context);
    if (FAILED(hr) || !device || !context) {
        result->gpuDetail = QStringLiteral("D3D11 device create failed");
        safeRelease(context);
        safeRelease(device);
        return;
    }

    ID3D11VideoDevice *videoDevice = nullptr;
    ID3D11VideoContext *videoContext = nullptr;
    ID3D11Texture2D *srcTex = nullptr;
    ID3D11Texture2D *dstTex = nullptr;
    ID3D11VideoProcessorEnumerator *enumerator = nullptr;
    ID3D11VideoProcessor *processor = nullptr;
    ID3D11VideoProcessorInputView *inputView = nullptr;
    ID3D11VideoProcessorOutputView *outputView = nullptr;

    auto cleanup = [&]() {
        safeRelease(outputView);
        safeRelease(inputView);
        safeRelease(processor);
        safeRelease(enumerator);
        safeRelease(dstTex);
        safeRelease(srcTex);
        safeRelease(videoContext);
        safeRelease(videoDevice);
        safeRelease(context);
        safeRelease(device);
    };

    if (FAILED(device->QueryInterface(__uuidof(ID3D11VideoDevice), reinterpret_cast<void **>(&videoDevice)))
        || FAILED(context->QueryInterface(__uuidof(ID3D11VideoContext), reinterpret_cast<void **>(&videoContext)))) {
        result->gpuDetail = QStringLiteral("D3D11 video interface unavailable");
        cleanup();
        return;
    }

    D3D11_TEXTURE2D_DESC srcDesc{};
    srcDesc.Width = 1920;
    srcDesc.Height = 1080;
    srcDesc.MipLevels = 1;
    srcDesc.ArraySize = 1;
    srcDesc.Format = DXGI_FORMAT_NV12;
    srcDesc.SampleDesc.Count = 1;
    srcDesc.Usage = D3D11_USAGE_DEFAULT;
    srcDesc.BindFlags = D3D11_BIND_DECODER | D3D11_BIND_SHADER_RESOURCE;
    hr = device->CreateTexture2D(&srcDesc, nullptr, &srcTex);
    if (FAILED(hr)) {
        srcDesc.BindFlags = D3D11_BIND_SHADER_RESOURCE;
        hr = device->CreateTexture2D(&srcDesc, nullptr, &srcTex);
    }
    if (FAILED(hr) || !srcTex) {
        result->gpuDetail = QStringLiteral("could not create 1080p NV12 test texture");
        cleanup();
        return;
    }

    D3D11_TEXTURE2D_DESC dstDesc{};
    dstDesc.Width = 2560;
    dstDesc.Height = 1440;
    dstDesc.MipLevels = 1;
    dstDesc.ArraySize = 1;
    dstDesc.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    dstDesc.SampleDesc.Count = 1;
    dstDesc.Usage = D3D11_USAGE_DEFAULT;
    dstDesc.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
    if (FAILED(device->CreateTexture2D(&dstDesc, nullptr, &dstTex)) || !dstTex) {
        result->gpuDetail = QStringLiteral("could not create 1440p test texture");
        cleanup();
        return;
    }

    D3D11_VIDEO_PROCESSOR_CONTENT_DESC content{};
    content.InputFrameFormat = D3D11_VIDEO_FRAME_FORMAT_PROGRESSIVE;
    content.InputWidth = 1920;
    content.InputHeight = 1080;
    content.OutputWidth = 2560;
    content.OutputHeight = 1440;
    content.Usage = D3D11_VIDEO_USAGE_PLAYBACK_NORMAL;
    if (FAILED(videoDevice->CreateVideoProcessorEnumerator(&content, &enumerator))
        || FAILED(videoDevice->CreateVideoProcessor(enumerator, 0, &processor))) {
        result->gpuDetail = QStringLiteral("video processor unavailable");
        cleanup();
        return;
    }

    D3D11_VIDEO_PROCESSOR_INPUT_VIEW_DESC inView{};
    inView.ViewDimension = D3D11_VPIV_DIMENSION_TEXTURE2D;
    D3D11_VIDEO_PROCESSOR_OUTPUT_VIEW_DESC outView{};
    outView.ViewDimension = D3D11_VPOV_DIMENSION_TEXTURE2D;
    if (FAILED(videoDevice->CreateVideoProcessorInputView(srcTex, enumerator, &inView, &inputView))
        || FAILED(videoDevice->CreateVideoProcessorOutputView(dstTex, enumerator, &outView, &outputView))) {
        result->gpuDetail = QStringLiteral("video processor views failed");
        cleanup();
        return;
    }

    D3D11_VIDEO_PROCESSOR_STREAM stream{};
    stream.Enable = TRUE;
    stream.pInputSurface = inputView;

    ID3D11Query *doneQuery = nullptr;
    D3D11_QUERY_DESC queryDesc{};
    queryDesc.Query = D3D11_QUERY_EVENT;
    if (FAILED(device->CreateQuery(&queryDesc, &doneQuery)) || !doneQuery) {
        result->gpuDetail = QStringLiteral("GPU completion query unavailable");
        cleanup();
        return;
    }

    auto waitGpu = [&]() -> bool {
        context->End(doneQuery);
        const DWORD start = GetTickCount();
        while (context->GetData(doneQuery, nullptr, 0, 0) == S_FALSE) {
            if (GetTickCount() - start > 1000)
                return false;
        }
        return true;
    };

    auto blitOnce = [&]() -> bool {
        if (FAILED(videoContext->VideoProcessorBlt(processor, outputView, 0, 1, &stream)))
            return false;
        return waitGpu();
    };

    for (int i = 0; i < 4; ++i) {
        if (!blitOnce()) {
            result->gpuDetail = QStringLiteral("GPU scale warmup failed");
            safeRelease(doneQuery);
            cleanup();
            return;
        }
    }

    std::vector<double> samples;
    samples.reserve(16);
    for (int i = 0; i < 16; ++i) {
        QElapsedTimer timer;
        timer.start();
        if (!blitOnce()) {
            result->gpuDetail = QStringLiteral("GPU scale blit failed");
            safeRelease(doneQuery);
            cleanup();
            return;
        }
        samples.push_back(timer.nsecsElapsed() / 1.0e6);
    }
    safeRelease(doneQuery);

    result->gpuScaleOk = true;
    result->gpuScaleMs = medianOf(samples);
    result->gpuDetail = QStringLiteral("1080p→1440p scale %1 ms").arg(result->gpuScaleMs, 0, 'f', 2);
    cleanup();
}
#endif

} // namespace

AutoOptimizeProbeResult runAutoOptimizeProbes(const AutoOptimizeProbeRequest &request,
                                              const AutoOptimizeProgressFn &progress,
                                              std::atomic<bool> *cancelFlag)
{
    AutoOptimizeProbeResult result;
#ifdef Q_OS_WINDOWS
    const HRESULT coHr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    const bool coInit = SUCCEEDED(coHr);
#endif

    report(progress, QStringLiteral("Reading CPU and display"), 8);
    detectCpu(&result);
    if (result.gpuName.isEmpty())
        result.gpuName = request.gpuNameHint;

    if (cancelled(cancelFlag)) {
        result.cancelled = true;
        goto done;
    }

    report(progress, QStringLiteral("Testing hardware decoders"), 22);
    {
        QStringList candidates;
#ifdef Q_OS_WINDOWS
        candidates = { QStringLiteral("d3d11va"), QStringLiteral("cuda"), QStringLiteral("vulkan") };
#elif defined(Q_OS_MACOS)
        candidates = { QStringLiteral("videotoolbox"), QStringLiteral("vulkan") };
#else
        candidates = { QStringLiteral("vaapi"), QStringLiteral("vulkan"), QStringLiteral("cuda") };
#endif
        for (const QString &name : candidates) {
            if (cancelled(cancelFlag)) {
                result.cancelled = true;
                goto done;
            }
            AutoOptimizeDecoderResult decoder;
            if (name == QLatin1String("vulkan") && request.runtimeVulkan) {
                decoder.name = name;
                decoder.ok = true;
                decoder.initMs = 0.0;
                decoder.detail = QStringLiteral("already active in the Vulkan renderer");
            } else {
                decoder = probeHwDecoder(name);
            }
            result.decoders.append(decoder);
            if (decoder.ok && (result.bestHwDecoder.isEmpty() || decoder.name == QLatin1String("vulkan")))
                result.bestHwDecoder = decoder.name;
        }
        result.hasHwDecoder = !result.bestHwDecoder.isEmpty();
    }

    if (cancelled(cancelFlag)) {
        result.cancelled = true;
        goto done;
    }

    report(progress, QStringLiteral("Testing CPU conversion speed"), 40);
    benchCpuConvert(&result);

    if (cancelled(cancelFlag)) {
        result.cancelled = true;
        goto done;
    }

    report(progress, QStringLiteral("Testing GPU adapter and upscalers"), 58);
#ifdef Q_OS_WINDOWS
    probeGpuAdapter(&result);
    if (result.gpuName.isEmpty())
        result.gpuName = request.gpuNameHint;
    if (result.gpuName.contains(QStringLiteral("nvidia"), Qt::CaseInsensitive))
        result.nvidia = true;
    if (result.gpuName.contains(QStringLiteral("amd"), Qt::CaseInsensitive)
        || result.gpuName.contains(QStringLiteral("radeon"), Qt::CaseInsensitive))
        result.amd = true;
    if (!result.dedicatedGpu)
        result.dedicatedGpu = result.nvidia || result.amd;
    probeRtxVsr(&result);
    benchGpuScale(&result);
#else
    result.gpuName = request.gpuNameHint;
    result.nvidia = result.gpuName.contains(QStringLiteral("nvidia"), Qt::CaseInsensitive);
    result.amd = result.gpuName.contains(QStringLiteral("amd"), Qt::CaseInsensitive);
    result.dedicatedGpu = result.nvidia || result.amd;
    result.gpuDetail = QStringLiteral("GPU scale bench is Windows-only");
#endif

    if (cancelled(cancelFlag)) {
        result.cancelled = true;
        goto done;
    }

    report(progress, QStringLiteral("Measuring network path"), 78);
    detectAdapter(&result, request.hostAddr, request.forceRemote);
    probeNetworkPath(&result, request, cancelFlag);

    report(progress, QStringLiteral("Choosing settings from test results"), 94);

done:
#ifdef Q_OS_WINDOWS
    if (coInit)
        CoUninitialize();
#endif
    return result;
}
