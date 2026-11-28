#ifndef CHIAKI_PERF_LOGGER_H
#define CHIAKI_PERF_LOGGER_H

#include <QFile>
#include <QMutex>
#include <QString>
#include <QtGlobal>
#include <cstdint>

/**
 * Lightweight, always-on performance telemetry logger for Remote Play sessions.
 * Records 2-second summaries (FPS, drops, decode-prep ms, GPU render ms, e2e ms)
 * to both chiaki_session_*.log (via qCInfo) and <log_dir>/chiaki_perf_latest.csv.
 */
class PerfLogger
{
public:
	struct SessionConfig {
		QString host;
		QString resolution;
		int fps = 0;
		int bitrate_kbps = 0;
		QString codec;
		QString hw_decoder;
		bool zero_copy = true;
		QString renderer;
		QString upscaler;
		QString upscale_target;
		bool vsync = false;
	};

	static PerfLogger &instance();

	void beginSession(const QString &log_dir, const SessionConfig &cfg);
	void recordDecodedFrame(qint64 prep_us, int src_w, int src_h, int32_t frames_lost);
	void recordRenderedFrame(qint64 render_us, qint64 e2e_us, int dst_w, int dst_h);
	void endSession(const QString &reason = QString());

private:
	PerfLogger() = default;
	~PerfLogger();
	PerfLogger(const PerfLogger &) = delete;
	PerfLogger &operator=(const PerfLogger &) = delete;

	void flushWindowLocked(qint64 now_us);

	QMutex mutex_;
	bool active_ = false;
	QFile csv_file_;
	qint64 session_start_us_ = 0;
	qint64 window_start_us_ = 0;

	// Window counters
	int win_rx_frames_ = 0;
	int win_present_frames_ = 0;
	int win_dropped_ = 0;
	qint64 win_prep_sum_us_ = 0;
	qint64 win_prep_max_us_ = 0;
	qint64 win_render_sum_us_ = 0;
	qint64 win_render_max_us_ = 0;
	qint64 win_e2e_sum_us_ = 0;
	qint64 win_e2e_max_us_ = 0;
	int last_src_w_ = 0;
	int last_src_h_ = 0;
	int last_dst_w_ = 0;
	int last_dst_h_ = 0;

	// Session totals
	qint64 total_rx_frames_ = 0;
	qint64 total_present_frames_ = 0;
	qint64 total_dropped_ = 0;
};

#endif // CHIAKI_PERF_LOGGER_H
