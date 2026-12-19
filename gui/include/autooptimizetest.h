#pragma once

#include <QList>
#include <QSize>
#include <QString>
#include <QStringList>
#include <atomic>
#include <functional>

struct AutoOptimizeProbeRequest
{
    QString hostAddr;
    QString gpuNameHint;
    QSize screenPx = QSize(1920, 1080);
    int refreshHz = 60;
    bool forceRemote = false;
    bool runtimeVulkan = false;
    bool targetPs5 = true;
};

struct AutoOptimizeDecoderResult
{
    QString name;
    bool ok = false;
    double initMs = 0.0;
    QString detail;
};

struct AutoOptimizeProbeResult
{
    QString cpuName;
    int cpuThreads = 1;
    double cpuConvertMs = 0.0;
    bool cpuFastEnough = true;

    QString gpuName;
    bool nvidia = false;
    bool amd = false;
    bool dedicatedGpu = false;
    quint64 dedicatedVramBytes = 0;
    bool rtxVsrAvailable = false;
    bool gpuScaleOk = false;
    double gpuScaleMs = 0.0;
    QString gpuDetail;

    QList<AutoOptimizeDecoderResult> decoders;
    QString bestHwDecoder;
    bool hasHwDecoder = false;

    bool isWifi = false;
    bool isWired = true;
    bool isRemote = false;
    int linkSpeedMbps = 0;
    QString adapterLabel;

    bool pingAttempted = false;
    bool pingReachable = false;
    double pingMedianMs = 0.0;
    double pingJitterMs = 0.0;
    double pingLossPercent = 0.0;
    QString pingTarget;
    QString pingDetail;

    bool cancelled = false;
};

using AutoOptimizeProgressFn = std::function<void(const QString &step, int percent)>;

AutoOptimizeProbeResult runAutoOptimizeProbes(const AutoOptimizeProbeRequest &request,
                                              const AutoOptimizeProgressFn &progress,
                                              std::atomic<bool> *cancelFlag);
