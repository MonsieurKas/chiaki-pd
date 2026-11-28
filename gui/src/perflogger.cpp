#include "perflogger.h"
#include "chiaki/time.h"

#include <QDir>
#include <QLoggingCategory>
#include <QMutexLocker>

Q_DECLARE_LOGGING_CATEGORY(chiakiGui)

namespace {
constexpr qint64 kFlushIntervalUs = 2000000;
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
		flushWindowLocked(static_cast<qint64>(chiaki_time_now_monotonic_us()));
		csv_file_.close();
		active_ = false;
	}

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	session_start_us_ = now_us;
	window_start_us_ = now_us;

	win_rx_frames_ = 0;
	win_present_frames_ = 0;
	win_dropped_ = 0;
	win_prep_sum_us_ = 0;
	win_prep_max_us_ = 0;
	win_render_sum_us_ = 0;
	win_render_max_us_ = 0;
	win_e2e_sum_us_ = 0;
	win_e2e_max_us_ = 0;
	last_src_w_ = 0;
	last_src_h_ = 0;
	last_dst_w_ = 0;
	last_dst_h_ = 0;
	total_rx_frames_ = 0;
	total_present_frames_ = 0;
	total_dropped_ = 0;

	if (!log_dir.isEmpty()) {
		QDir().mkpath(log_dir);
		const QString csv_path = QDir(log_dir).filePath(QStringLiteral("chiaki_perf_latest.csv"));
		csv_file_.setFileName(csv_path);
		if (csv_file_.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
			csv_file_.write("elapsed_s,rx_fps,present_fps,dropped,prep_avg_ms,prep_max_ms,render_avg_ms,render_max_ms,e2e_avg_ms,e2e_max_ms,src_res,dst_res\n");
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
		<< " upscaler=" << cfg.upscaler
		<< " target=" << cfg.upscale_target
		<< " vsync=" << (cfg.vsync ? 1 : 0);
}

void PerfLogger::recordDecodedFrame(qint64 prep_us, int src_w, int src_h, int32_t frames_lost)
{
	QMutexLocker locker(&mutex_);
	if (!active_)
		return;

	win_rx_frames_++;
	total_rx_frames_++;
	if (frames_lost > 0) {
		win_dropped_ += frames_lost;
		total_dropped_ += frames_lost;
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

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	if (now_us - window_start_us_ >= kFlushIntervalUs)
		flushWindowLocked(now_us);
}

void PerfLogger::recordRenderedFrame(qint64 render_us, qint64 e2e_us, int dst_w, int dst_h)
{
	QMutexLocker locker(&mutex_);
	if (!active_)
		return;

	win_present_frames_++;
	total_present_frames_++;
	if (render_us > 0) {
		win_render_sum_us_ += render_us;
		if (render_us > win_render_max_us_)
			win_render_max_us_ = render_us;
	}
	if (e2e_us > 0) {
		win_e2e_sum_us_ += e2e_us;
		if (e2e_us > win_e2e_max_us_)
			win_e2e_max_us_ = e2e_us;
	}
	if (dst_w > 0 && dst_h > 0) {
		last_dst_w_ = dst_w;
		last_dst_h_ = dst_h;
	}

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	if (now_us - window_start_us_ >= kFlushIntervalUs)
		flushWindowLocked(now_us);
}

void PerfLogger::flushWindowLocked(qint64 now_us)
{
	const qint64 win_us = now_us - window_start_us_;
	if (win_us <= 0 || (win_rx_frames_ == 0 && win_present_frames_ == 0 && win_dropped_ == 0)) {
		window_start_us_ = now_us;
		return;
	}

	const double elapsed_s = static_cast<double>(now_us - session_start_us_) / 1000000.0;
	const double win_s = static_cast<double>(win_us) / 1000000.0;
	const double rx_fps = static_cast<double>(win_rx_frames_) / win_s;
	const double present_fps = static_cast<double>(win_present_frames_) / win_s;

	const double prep_avg_ms = win_rx_frames_ > 0
		? (static_cast<double>(win_prep_sum_us_) / win_rx_frames_) / 1000.0 : 0.0;
	const double prep_max_ms = static_cast<double>(win_prep_max_us_) / 1000.0;

	const double render_avg_ms = win_present_frames_ > 0
		? (static_cast<double>(win_render_sum_us_) / win_present_frames_) / 1000.0 : 0.0;
	const double render_max_ms = static_cast<double>(win_render_max_us_) / 1000.0;

	const double e2e_avg_ms = win_present_frames_ > 0
		? (static_cast<double>(win_e2e_sum_us_) / win_present_frames_) / 1000.0 : 0.0;
	const double e2e_max_ms = static_cast<double>(win_e2e_max_us_) / 1000.0;

	const QString src_res = QStringLiteral("%1x%2").arg(last_src_w_).arg(last_src_h_);
	const QString dst_res = QStringLiteral("%1x%2").arg(last_dst_w_).arg(last_dst_h_);

	qCInfo(chiakiGui).nospace()
		<< "[perf] rx_fps=" << QString::number(rx_fps, 'f', 1)
		<< " present_fps=" << QString::number(present_fps, 'f', 1)
		<< " dropped=" << win_dropped_
		<< " prep_ms=" << QString::number(prep_avg_ms, 'f', 2) << "/" << QString::number(prep_max_ms, 'f', 2)
		<< " render_ms=" << QString::number(render_avg_ms, 'f', 2) << "/" << QString::number(render_max_ms, 'f', 2)
		<< " e2e_ms=" << QString::number(e2e_avg_ms, 'f', 2) << "/" << QString::number(e2e_max_ms, 'f', 2)
		<< " res=" << src_res << "->" << dst_res;

	if (csv_file_.isOpen()) {
		const QString line = QStringLiteral("%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12\n")
			.arg(QString::number(elapsed_s, 'f', 2))
			.arg(QString::number(rx_fps, 'f', 2))
			.arg(QString::number(present_fps, 'f', 2))
			.arg(win_dropped_)
			.arg(QString::number(prep_avg_ms, 'f', 3))
			.arg(QString::number(prep_max_ms, 'f', 3))
			.arg(QString::number(render_avg_ms, 'f', 3))
			.arg(QString::number(render_max_ms, 'f', 3))
			.arg(QString::number(e2e_avg_ms, 'f', 3))
			.arg(QString::number(e2e_max_ms, 'f', 3))
			.arg(src_res)
			.arg(dst_res);
		csv_file_.write(line.toUtf8());
		csv_file_.flush();
	}

	window_start_us_ = now_us;
	win_rx_frames_ = 0;
	win_present_frames_ = 0;
	win_dropped_ = 0;
	win_prep_sum_us_ = 0;
	win_prep_max_us_ = 0;
	win_render_sum_us_ = 0;
	win_render_max_us_ = 0;
	win_e2e_sum_us_ = 0;
	win_e2e_max_us_ = 0;
}

void PerfLogger::endSession(const QString &reason)
{
	QMutexLocker locker(&mutex_);
	if (!active_)
		return;

	const qint64 now_us = static_cast<qint64>(chiaki_time_now_monotonic_us());
	flushWindowLocked(now_us);
	const double duration_s = static_cast<double>(now_us - session_start_us_) / 1000000.0;

	qCInfo(chiakiGui).nospace()
		<< "[perf] session_end"
		<< " duration_s=" << QString::number(duration_s, 'f', 2)
		<< " total_rx=" << total_rx_frames_
		<< " total_present=" << total_present_frames_
		<< " total_dropped=" << total_dropped_
		<< " reason=" << (reason.isEmpty() ? QStringLiteral("normal") : reason);

	if (csv_file_.isOpen())
		csv_file_.close();
	active_ = false;
}
