#ifndef CHIAKI_PERF_LOGGER_H
#define CHIAKI_PERF_LOGGER_H

#include <QFile>
#include <QMutex>
#include <QString>
#include <QtGlobal>
#include <cstdint>

/**
 * Lightweight, always-on performance telemetry logger for Remote Play sessions.
 * Records 2-second summaries (FPS, drops, overwrites, stale repeats, frame-pacing
 * stutters, max frame delta, decode-prep ms, render submit ms, swap/VSync ms, and
 * true decode-to-present e2e ms) to both chiaki_session_*.log (via qCInfo) and
 * <log_dir>/chiaki_perf_latest.csv.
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
		QString gpu;
		QString present_mode;
		double display_hz = 0.0;
		bool direct_mapping = true;
		bool deferred_swap = false;
		int audio_buffer_bytes = 0;
		QString upscaler;
		QString upscale_target;
		bool vsync = false;
	};

	static PerfLogger &instance();

	void beginSession(const QString &log_dir, const SessionConfig &cfg);
	void recordDecodedFrame(qint64 prep_us, qint64 dec_us, qint64 rx_dt_us, int src_w, int src_h, int32_t frames_lost);
	void recordDroppedOverwrite();
	void recordPresentedFrame(qint64 render_us,
	                          qint64 swap_us,
	                          qint64 e2e_us,
	                          qint64 present_complete_us,
	                          int dst_w,
	                          int dst_h,
	                          bool is_new_video_frame);
	void endSession(const QString &reason = QString());

private:
	PerfLogger() = default;
	~PerfLogger();
	PerfLogger(const PerfLogger &) = delete;
	PerfLogger &operator=(const PerfLogger &) = delete;

	void flushWindowLocked(qint64 now_us);

	QMutex mutex_;
	bool active_ = false;
	bool seen_first_video_frame_ = false;
	QFile csv_file_;
	qint64 session_start_us_ = 0;
	qint64 window_start_us_ = 0;
	qint64 stutter_threshold_us_ = 25000;
	qint64 big_stutter_threshold_us_ = 50000;
	qint64 last_present_complete_us_ = 0;

	// Window counters
	int win_rx_frames_ = 0;
	int win_present_frames_ = 0;
	int win_dropped_ = 0;
	int win_overwritten_ = 0;
	int win_repeats_ = 0;
	int win_stutters_ = 0;
	int win_big_stutters_ = 0;
	int win_rx_stutters_ = 0;
	qint64 win_dt_max_us_ = 0;
	qint64 win_rx_dt_max_us_ = 0;
	qint64 win_dec_sum_us_ = 0;
	qint64 win_dec_max_us_ = 0;
	qint64 win_prep_sum_us_ = 0;
	qint64 win_prep_max_us_ = 0;
	qint64 win_render_sum_us_ = 0;
	qint64 win_render_max_us_ = 0;
	qint64 win_swap_sum_us_ = 0;
	qint64 win_swap_max_us_ = 0;
	int win_e2e_samples_ = 0;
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
	qint64 total_overwritten_ = 0;
	qint64 total_repeats_ = 0;
	qint64 total_stutters_ = 0;
	qint64 total_big_stutters_ = 0;
	qint64 total_rx_stutters_ = 0;
	qint64 session_dt_max_us_ = 0;
	qint64 session_rx_dt_max_us_ = 0;
	qint64 session_e2e_max_us_ = 0;
};

#endif // CHIAKI_PERF_LOGGER_H
