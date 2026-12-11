#include "perflogger.h"
#include "chiaki/time.h"

#include <QDir>
#include <QLoggingCategory>
#include <QMutexLocker>

Q_DECLARE_LOGGING_CATEGORY(chiakiGui)

namespace {
constexpr qint64 kFlushIntervalUs = 2000000;
constexpr qint64 kDecodeFallbackFlushDelayUs = 250000;
}

PerfLogger &PerfLogger::instance()
{
	static PerfLogger inst;
	return inst;
}

PerfLogger::~PerfLogger()
{
	endSession();
}

void PerfLogger::beginSession(const QString &log_dir, const SessionConfig &cfg)
{
	QMutexLocker locker(&mutex_);
	if (active_) {
		if (seen_first_video_frame_)
			flushWindowLocked(static_cast<qint64>(chiaki_time_now_monotonic_us()));
		csv_file_.close();
		active_ = false;
	}

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	session_start_us_ = now_us;
	window_start_us_ = now_us;
	seen_first_video_frame_ = false;
	last_present_complete_us_ = 0;
	stutter_threshold_us_ = cfg.fps > 0
		? static_cast<qint64>((1500000.0 / static_cast<double>(cfg.fps)) + 0.5)
		: 25000;
	big_stutter_threshold_us_ = cfg.fps > 0
		? static_cast<qint64>((3000000.0 / static_cast<double>(cfg.fps)) + 0.5)
		: 50000;

	win_rx_frames_ = 0;
	win_present_frames_ = 0;
	win_dropped_ = 0;
	win_overwritten_ = 0;
	win_repeats_ = 0;
	win_stutters_ = 0;
	win_big_stutters_ = 0;
	win_rx_stutters_ = 0;
	win_dt_max_us_ = 0;
	win_rx_dt_max_us_ = 0;
	win_dec_sum_us_ = 0;
	win_dec_max_us_ = 0;
	win_prep_sum_us_ = 0;
	win_prep_max_us_ = 0;
	win_render_sum_us_ = 0;
	win_render_max_us_ = 0;
	win_swap_sum_us_ = 0;
	win_swap_max_us_ = 0;
	win_e2e_samples_ = 0;
	win_e2e_sum_us_ = 0;
	win_e2e_max_us_ = 0;
	last_src_w_ = 0;
	last_src_h_ = 0;
	last_dst_w_ = 0;
	last_dst_h_ = 0;
	total_rx_frames_ = 0;
	total_present_frames_ = 0;
	total_dropped_ = 0;
	total_overwritten_ = 0;
	total_repeats_ = 0;
	total_stutters_ = 0;
	total_big_stutters_ = 0;
	total_rx_stutters_ = 0;
	session_dt_max_us_ = 0;
	session_rx_dt_max_us_ = 0;
	session_e2e_max_us_ = 0;

	if (!log_dir.isEmpty()) {
		QDir().mkpath(log_dir);
		const QString csv_path = QDir(log_dir).filePath(QStringLiteral("chiaki_perf_latest.csv"));
		csv_file_.setFileName(csv_path);
		if (csv_file_.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
			csv_file_.write(
				"elapsed_s,rx_fps,present_fps,dropped,overwritten,repeats,stutters,dt_max_ms,"
				"rx_stutters,rx_dt_max_ms,dec_avg_ms,dec_max_ms,"
				"prep_avg_ms,prep_max_ms,render_avg_ms,render_max_ms,swap_avg_ms,swap_max_ms,"
				"e2e_avg_ms,e2e_max_ms,src_res,dst_res,big_stutters\n");
			csv_file_.flush();
		} else {
			qCWarning(chiakiGui) << "[perf] failed to open telemetry CSV:" << csv_path;
		}
	}

	active_ = true;
	qCInfo(chiakiGui).nospace()
		<< "[perf] session_start"
		<< " res=" << cfg.resolution
		<< " fps=" << cfg.fps
		<< " bitrate_kbps=" << cfg.bitrate_kbps
		<< " codec=" << cfg.codec
		<< " hw_decoder=" << (cfg.hw_decoder.isEmpty() ? QStringLiteral("sw") : cfg.hw_decoder)
		<< " zero_copy=" << (cfg.zero_copy ? 1 : 0)
		<< " renderer=" << cfg.renderer
		<< " gpu=" << (cfg.gpu.isEmpty() ? QStringLiteral("unknown") : cfg.gpu)
		<< " present_mode=" << (cfg.present_mode.isEmpty() ? QStringLiteral("unknown") : cfg.present_mode)
		<< " display_hz=" << QString::number(cfg.display_hz, 'f', 2)
		<< " direct_map=" << (cfg.direct_mapping ? 1 : 0)
		<< " deferred_swap=" << (cfg.deferred_swap ? 1 : 0)
		<< " audio_buf=" << cfg.audio_buffer_bytes
		<< " upscaler=" << cfg.upscaler
		<< " target=" << cfg.upscale_target
		<< " vsync=" << (cfg.vsync ? 1 : 0);
}

void PerfLogger::recordDecodedFrame(qint64 prep_us, qint64 dec_us, qint64 rx_dt_us, int src_w, int src_h, int32_t frames_lost)
{
	QMutexLocker locker(&mutex_);
	if (!active_)
		return;

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	const bool was_seen_first = seen_first_video_frame_;
	if (!seen_first_video_frame_ && src_w > 0 && src_h > 0) {
		seen_first_video_frame_ = true;
		window_start_us_ = now_us;
		last_present_complete_us_ = 0;
	}

	win_rx_frames_++;
	total_rx_frames_++;
	if (frames_lost > 0) {
		win_dropped_ += frames_lost;
		total_dropped_ += frames_lost;
	}
	if (was_seen_first && rx_dt_us > 0) {
		if (rx_dt_us > win_rx_dt_max_us_)
			win_rx_dt_max_us_ = rx_dt_us;
		if (rx_dt_us > session_rx_dt_max_us_)
			session_rx_dt_max_us_ = rx_dt_us;
		if (rx_dt_us >= stutter_threshold_us_) {
			win_rx_stutters_++;
			total_rx_stutters_++;
		}
	}
	if (dec_us > 0) {
		win_dec_sum_us_ += dec_us;
		if (dec_us > win_dec_max_us_)
			win_dec_max_us_ = dec_us;
	}
	if (prep_us > 0) {
		win_prep_sum_us_ += prep_us;
		if (prep_us > win_prep_max_us_)
			win_prep_max_us_ = prep_us;
	}
	if (src_w > 0 && src_h > 0) {
		last_src_w_ = src_w;
		last_src_h_ = src_h;
	}

	if (seen_first_video_frame_ && now_us - window_start_us_ >= kFlushIntervalUs + kDecodeFallbackFlushDelayUs)
		flushWindowLocked(now_us);
}

void PerfLogger::recordDroppedOverwrite()
{
	QMutexLocker locker(&mutex_);
	if (!active_ || !seen_first_video_frame_)
		return;
	win_overwritten_++;
	total_overwritten_++;
}

void PerfLogger::recordPresentedFrame(qint64 render_us,
                                      qint64 swap_us,
                                      qint64 e2e_us,
                                      qint64 present_complete_us,
                                      int dst_w,
                                      int dst_h,
                                      bool is_new_video_frame)
{
	QMutexLocker locker(&mutex_);
	if (!active_ || !seen_first_video_frame_)
		return;

	win_present_frames_++;
	total_present_frames_++;
	if (!is_new_video_frame) {
		win_repeats_++;
		total_repeats_++;
	}

	const qint64 now_us = present_complete_us > 0
		? present_complete_us
		: static_cast<qint64>(chiaki_time_now_monotonic_us());

	if (last_present_complete_us_ > 0 && now_us > last_present_complete_us_) {
		const qint64 dt_us = now_us - last_present_complete_us_;
		if (dt_us > win_dt_max_us_)
			win_dt_max_us_ = dt_us;
		if (dt_us > session_dt_max_us_)
			session_dt_max_us_ = dt_us;
		if (dt_us >= stutter_threshold_us_) {
			win_stutters_++;
			total_stutters_++;
		}
		if (dt_us >= big_stutter_threshold_us_) {
			win_big_stutters_++;
			total_big_stutters_++;
		}
	}
	last_present_complete_us_ = now_us;

	if (render_us > 0) {
		win_render_sum_us_ += render_us;
		if (render_us > win_render_max_us_)
			win_render_max_us_ = render_us;
	}
	if (swap_us > 0) {
		win_swap_sum_us_ += swap_us;
		if (swap_us > win_swap_max_us_)
			win_swap_max_us_ = swap_us;
	}
	if (is_new_video_frame && e2e_us > 0) {
		win_e2e_samples_++;
		win_e2e_sum_us_ += e2e_us;
		if (e2e_us > win_e2e_max_us_)
			win_e2e_max_us_ = e2e_us;
		if (e2e_us > session_e2e_max_us_)
			session_e2e_max_us_ = e2e_us;
	}
	if (dst_w > 0 && dst_h > 0) {
		last_dst_w_ = dst_w;
		last_dst_h_ = dst_h;
	}

	if (now_us - window_start_us_ >= kFlushIntervalUs)
		flushWindowLocked(now_us);
}

void PerfLogger::flushWindowLocked(qint64 now_us)
{
	const qint64 win_us = now_us - window_start_us_;
	if (win_us <= 0 || (win_rx_frames_ == 0 && win_present_frames_ == 0 && win_dropped_ == 0 && win_overwritten_ == 0)) {
		window_start_us_ = now_us;
		return;
	}

	const double elapsed_s = static_cast<double>(now_us - session_start_us_) / 1000000.0;
	const double win_s = static_cast<double>(win_us) / 1000000.0;
	const double rx_fps = static_cast<double>(win_rx_frames_) / win_s;
	const double present_fps = static_cast<double>(win_present_frames_) / win_s;

	const double dt_max_ms = static_cast<double>(win_dt_max_us_) / 1000.0;
	const double rx_dt_max_ms = static_cast<double>(win_rx_dt_max_us_) / 1000.0;
	const double dec_avg_ms = win_rx_frames_ > 0
		? (static_cast<double>(win_dec_sum_us_) / win_rx_frames_) / 1000.0 : 0.0;
	const double dec_max_ms = static_cast<double>(win_dec_max_us_) / 1000.0;
	const double prep_avg_ms = win_rx_frames_ > 0
		? (static_cast<double>(win_prep_sum_us_) / win_rx_frames_) / 1000.0 : 0.0;
	const double prep_max_ms = static_cast<double>(win_prep_max_us_) / 1000.0;

	const double render_avg_ms = win_present_frames_ > 0
		? (static_cast<double>(win_render_sum_us_) / win_present_frames_) / 1000.0 : 0.0;
	const double render_max_ms = static_cast<double>(win_render_max_us_) / 1000.0;

	const double swap_avg_ms = win_present_frames_ > 0
		? (static_cast<double>(win_swap_sum_us_) / win_present_frames_) / 1000.0 : 0.0;
	const double swap_max_ms = static_cast<double>(win_swap_max_us_) / 1000.0;

	const double e2e_avg_ms = win_e2e_samples_ > 0
		? (static_cast<double>(win_e2e_sum_us_) / win_e2e_samples_) / 1000.0 : 0.0;
	const double e2e_max_ms = static_cast<double>(win_e2e_max_us_) / 1000.0;

	const QString src_res = QStringLiteral("%1x%2").arg(last_src_w_).arg(last_src_h_);
	const QString dst_res = QStringLiteral("%1x%2").arg(last_dst_w_).arg(last_dst_h_);

	qCInfo(chiakiGui).nospace()
		<< "[perf] rx_fps=" << QString::number(rx_fps, 'f', 1)
		<< " present_fps=" << QString::number(present_fps, 'f', 1)
		<< " dropped=" << win_dropped_
		<< " ovw=" << win_overwritten_
		<< " rep=" << win_repeats_
		<< " stut=" << win_stutters_
		<< " big_stut=" << win_big_stutters_
		<< " dt_max_ms=" << QString::number(dt_max_ms, 'f', 2)
		<< " rx_stut=" << win_rx_stutters_
		<< " rx_dt_max_ms=" << QString::number(rx_dt_max_ms, 'f', 2)
		<< " dec_ms=" << QString::number(dec_avg_ms, 'f', 2) << "/" << QString::number(dec_max_ms, 'f', 2)
		<< " prep_ms=" << QString::number(prep_avg_ms, 'f', 2) << "/" << QString::number(prep_max_ms, 'f', 2)
		<< " render_ms=" << QString::number(render_avg_ms, 'f', 2) << "/" << QString::number(render_max_ms, 'f', 2)
		<< " swap_ms=" << QString::number(swap_avg_ms, 'f', 2) << "/" << QString::number(swap_max_ms, 'f', 2)
		<< " e2e_ms=" << QString::number(e2e_avg_ms, 'f', 2) << "/" << QString::number(e2e_max_ms, 'f', 2)
		<< " res=" << src_res << "->" << dst_res;

	if (csv_file_.isOpen()) {
		const QString line = QStringLiteral("%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,%16,%17,%18,%19,%20,%21,%22,%23\n")
			.arg(QString::number(elapsed_s, 'f', 2))
			.arg(QString::number(rx_fps, 'f', 2))
			.arg(QString::number(present_fps, 'f', 2))
			.arg(win_dropped_)
			.arg(win_overwritten_)
			.arg(win_repeats_)
			.arg(win_stutters_)
			.arg(QString::number(dt_max_ms, 'f', 3))
			.arg(win_rx_stutters_)
			.arg(QString::number(rx_dt_max_ms, 'f', 3))
			.arg(QString::number(dec_avg_ms, 'f', 3))
			.arg(QString::number(dec_max_ms, 'f', 3))
			.arg(QString::number(prep_avg_ms, 'f', 3))
			.arg(QString::number(prep_max_ms, 'f', 3))
			.arg(QString::number(render_avg_ms, 'f', 3))
			.arg(QString::number(render_max_ms, 'f', 3))
			.arg(QString::number(swap_avg_ms, 'f', 3))
			.arg(QString::number(swap_max_ms, 'f', 3))
			.arg(QString::number(e2e_avg_ms, 'f', 3))
			.arg(QString::number(e2e_max_ms, 'f', 3))
			.arg(src_res)
			.arg(dst_res)
			.arg(win_big_stutters_);
		csv_file_.write(line.toUtf8());
		csv_file_.flush();
	}

	window_start_us_ = now_us;
	win_rx_frames_ = 0;
	win_present_frames_ = 0;
	win_dropped_ = 0;
	win_overwritten_ = 0;
	win_repeats_ = 0;
	win_stutters_ = 0;
	win_big_stutters_ = 0;
	win_rx_stutters_ = 0;
	win_dt_max_us_ = 0;
	win_rx_dt_max_us_ = 0;
	win_dec_sum_us_ = 0;
	win_dec_max_us_ = 0;
	win_prep_sum_us_ = 0;
	win_prep_max_us_ = 0;
	win_render_sum_us_ = 0;
	win_render_max_us_ = 0;
	win_swap_sum_us_ = 0;
	win_swap_max_us_ = 0;
	win_e2e_samples_ = 0;
	win_e2e_sum_us_ = 0;
	win_e2e_max_us_ = 0;
}

void PerfLogger::endSession(const QString &reason)
{
	QMutexLocker locker(&mutex_);
	if (!active_)
		return;

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	if (seen_first_video_frame_)
		flushWindowLocked(now_us);
	const double duration_s = static_cast<double>(now_us - session_start_us_) / 1000000.0;

	qCInfo(chiakiGui).nospace()
		<< "[perf] session_end"
		<< " duration_s=" << QString::number(duration_s, 'f', 2)
		<< " total_rx=" << total_rx_frames_
		<< " total_present=" << total_present_frames_
		<< " total_dropped=" << total_dropped_
		<< " total_overwritten=" << total_overwritten_
		<< " total_repeats=" << total_repeats_
		<< " total_stutters=" << total_stutters_
		<< " total_big_stutters=" << total_big_stutters_
		<< " total_rx_stutters=" << total_rx_stutters_
		<< " max_dt_ms=" << QString::number(static_cast<double>(session_dt_max_us_) / 1000.0, 'f', 2)
		<< " max_rx_dt_ms=" << QString::number(static_cast<double>(session_rx_dt_max_us_) / 1000.0, 'f', 2)
		<< " max_e2e_ms=" << QString::number(static_cast<double>(session_e2e_max_us_) / 1000.0, 'f', 2)
		<< " reason=" << (reason.isEmpty() ? QStringLiteral("normal") : reason);

	if (csv_file_.isOpen())
		csv_file_.close();
	active_ = false;
	seen_first_video_frame_ = false;
}
