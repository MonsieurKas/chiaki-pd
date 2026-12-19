#include "autooptimizetest.h"

#include <QCoreApplication>
#include <QLoggingCategory>
#include <cstdio>

Q_LOGGING_CATEGORY(chiakiGui, "chiaki.gui")

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    AutoOptimizeProbeRequest request;
    request.runtimeVulkan = true;
    request.screenPx = QSize(2560, 1440);
    request.refreshHz = 60;
    if (argc > 1)
        request.hostAddr = QString::fromLocal8Bit(argv[1]);

    const AutoOptimizeProbeResult result = runAutoOptimizeProbes(
        request,
        [](const QString &step, int percent) {
            std::printf("[%3d%%] %s\n", percent, qPrintable(step));
        },
        nullptr);

    std::printf("CPU: %s (%d threads), convert %.2f ms, fast=%d\n",
                qPrintable(result.cpuName), result.cpuThreads, result.cpuConvertMs, result.cpuFastEnough ? 1 : 0);
    std::printf("GPU: %s nvidia=%d amd=%d dedicated=%d vram=%llu\n",
                qPrintable(result.gpuName), result.nvidia ? 1 : 0, result.amd ? 1 : 0,
                result.dedicatedGpu ? 1 : 0, static_cast<unsigned long long>(result.dedicatedVramBytes));
    std::printf("RTX VSR: %d\n", result.rtxVsrAvailable ? 1 : 0);
    std::printf("GPU scale: ok=%d %.2f ms (%s)\n",
                result.gpuScaleOk ? 1 : 0, result.gpuScaleMs, qPrintable(result.gpuDetail));
    for (const AutoOptimizeDecoderResult &decoder : result.decoders) {
        std::printf("Decoder %s: %s (%.1f ms) %s\n",
                    qPrintable(decoder.name), decoder.ok ? "OK" : "FAIL",
                    decoder.initMs, qPrintable(decoder.detail));
    }
    std::printf("Best HW decoder: %s\n", qPrintable(result.bestHwDecoder));
    std::printf("Adapter: %s wifi=%d remote=%d speed=%d\n",
                qPrintable(result.adapterLabel), result.isWifi ? 1 : 0,
                result.isRemote ? 1 : 0, result.linkSpeedMbps);
    std::printf("Ping %s: reachable=%d %s\n",
                qPrintable(result.pingTarget), result.pingReachable ? 1 : 0, qPrintable(result.pingDetail));
    return result.cancelled ? 2 : 0;
}
