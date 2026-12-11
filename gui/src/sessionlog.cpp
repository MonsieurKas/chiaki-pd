// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <sessionlog.h>
#include <chiaki/log.h>

#include <QStandardPaths>
#include <QDir>
#include <QRegularExpression>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QPair>
#include <QVector>
#include <QThread>
#include <algorithm>

static void LogCb(ChiakiLogLevel level, const char *msg, void *user);
static QString SanitizeLogMessage(const QString &msg);

SessionLog::SessionLog(StreamSession *session, uint32_t level_mask, const QString &filename, bool sanitize)
	: session(session), shutdown(false), sanitize(sanitize)
{
	chiaki_log_init(&log, level_mask, LogCb, this);

	if(filename.isEmpty())
	{
		file = nullptr;
		CHIAKI_LOGI(&log, "Logging to file disabled");
	}
	else
	{
		file = new QFile(filename);
		if(!file->open(QIODevice::ReadWrite))
		{
			delete file;
			file = nullptr;
			CHIAKI_LOGI(&log, "Failed to open file %s for logging", filename.toLocal8Bit().constData());
		}
		else
		{
			CHIAKI_LOGI(&log, "Logging to file %s", filename.toLocal8Bit().constData());
		}
	}

	CHIAKI_LOGI(&log, "Chiaki Version " CHIAKI_VERSION);
}

SessionLog::~SessionLog()
{
	PrepareShutdown();
}

void SessionLog::PrepareShutdown()
{
	// Signal that we're shutting down - no more logging allowed
	shutdown.storeRelaxed(true);

	// Wait a moment for any in-flight log calls to complete
	QThread::msleep(10);

	// Now safe to clean up
	QMutexLocker lock(&file_mutex);
	if(file)
	{
		file->flush();
		delete file;
		file = nullptr;
	}
}

void SessionLog::Log(ChiakiLogLevel level, const char *msg)
{
	QString sanitized_msg = sanitize ? SanitizeLogMessage(QString::fromUtf8(msg)) : QString::fromUtf8(msg);
	QByteArray sanitized_utf8 = sanitized_msg.toUtf8();
	const char *output_msg = sanitized_utf8.constData();

	// Check if we're shutting down - if so, skip file logging
	if(shutdown.loadRelaxed())
	{
		chiaki_log_cb_print(level, output_msg, nullptr);
		return;
	}

	chiaki_log_cb_print(level, output_msg, nullptr);

	QMutexLocker lock(&file_mutex);
	if(file && !shutdown.loadRelaxed())
	{
		static const QString date_format = "yyyy-MM-dd HH:mm:ss.zzz";
		QString str = QString("[%1] [%2] %3\n").arg(
				QDateTime::currentDateTime().toString(date_format),
				QString(chiaki_log_level_char(level)),
				sanitized_msg);

		file->write(str.toLocal8Bit());
		file->flush();

		constexpr qint64 kMaxSessionLogBytes = 10LL * 1024 * 1024;
		if(file->size() >= kMaxSessionLogBytes)
		{
			file->write("\n[SessionLog] Reached 10 MB log size limit; further file output suppressed.\n");
			file->flush();
			delete file;
			file = nullptr;
		}
	}
}

class SessionLogPrivate
{
	public:
		static void Log(SessionLog *log, ChiakiLogLevel level, const char *msg) { log->Log(level, msg); }
};

static void LogCb(ChiakiLogLevel level, const char *msg, void *user)
{
	auto log = reinterpret_cast<SessionLog *>(user);
	SessionLogPrivate::Log(log, level, msg);
}

// Heap-allocated regexes that intentionally outlive static destruction,
// preventing use-after-free when background threads (e.g. takion) log
// while the process is shutting down.
static const QRegularExpression &sanitize_ipv4_re()
{
	static const auto *re = new QRegularExpression(
		R"(\b(?:(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)\.){3}(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)\b)");
	return *re;
}
static const QRegularExpression &sanitize_ipv6_re()
{
	static const auto *re = new QRegularExpression(
		R"((?<![0-9A-Za-z])\[?(?:(?:[0-9A-Fa-f]{1,4}:){3,7}[0-9A-Fa-f]{1,4}|(?:[0-9A-Fa-f]{0,4}:){0,7}::(?:[0-9A-Fa-f]{0,4}:){0,7}[0-9A-Fa-f]{0,4})\]?(?![0-9A-Za-z]))");
	return *re;
}
static const QRegularExpression &sanitize_labeled_secret_re()
{
	static const auto *re = new QRegularExpression(
		R"((((?:console|host|server|session|account|psn|public|remote)\s+(?:id|ip|address)|duid)\s*:\s*)([^\s,;]+))",
		QRegularExpression::CaseInsensitiveOption);
	return *re;
}
static const QRegularExpression &sanitize_session_id_token_re()
{
	static const auto *re = new QRegularExpression(
		R"((session\s+id\s+)([A-Za-z0-9+/=_-]{8,}))",
		QRegularExpression::CaseInsensitiveOption);
	return *re;
}
static const QRegularExpression &sanitize_uuid_re()
{
	static const auto *re = new QRegularExpression(
		R"(\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}\b)");
	return *re;
}
static const QRegularExpression &sanitize_long_hex_re()
{
	static const auto *re = new QRegularExpression(
		R"(\b[a-fA-F0-9]{16,}\b)");
	return *re;
}
static const QRegularExpression &sanitize_account_id_re()
{
	static const auto *re = new QRegularExpression(
		R"((account(?:_id)?\s*=\s*)([^\s,;]+))", QRegularExpression::CaseInsensitiveOption);
	return *re;
}
static const QRegularExpression &sanitize_duid_re()
{
	static const auto *re = new QRegularExpression(
		R"((duid\s*=\s*)([^\s,;]+))", QRegularExpression::CaseInsensitiveOption);
	return *re;
}
static const QRegularExpression &sanitize_session_id_eq_re()
{
	static const auto *re = new QRegularExpression(
		R"((session\s+id\s*=\s*)([^\s,;]+))", QRegularExpression::CaseInsensitiveOption);
	return *re;
}

static QString SanitizeLogMessage(const QString &msg)
{
	QString sanitized = msg;

	sanitized.replace(sanitize_ipv4_re(), QStringLiteral("<redacted-ipv4>"));
	sanitized.replace(sanitize_ipv6_re(), QStringLiteral("<redacted-ipv6>"));
	sanitized.replace(sanitize_labeled_secret_re(), QStringLiteral("\\1<redacted>"));
	sanitized.replace(sanitize_account_id_re(), QStringLiteral("\\1<redacted>"));
	sanitized.replace(sanitize_duid_re(), QStringLiteral("\\1<redacted>"));
	sanitized.replace(sanitize_session_id_eq_re(), QStringLiteral("\\1<redacted>"));
	sanitized.replace(sanitize_session_id_token_re(), QStringLiteral("\\1<redacted>"));
	sanitized.replace(sanitize_uuid_re(), QStringLiteral("<redacted-uuid>"));

	// Catch unlabeled long hex identifiers, which commonly occur in console IDs and device UIDs.
	sanitized.replace(sanitize_long_hex_re(), QStringLiteral("<redacted-hex>"));

	return sanitized;
}

#define KEEP_LOG_FILES_COUNT 5
#define MAX_LOG_DIR_BYTES (25LL * 1024 * 1024)
#define MAX_LOG_AGE_DAYS 14

QString GetLogBaseDir()
{
	auto base_dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
	if(base_dir.isEmpty())
		return QString();

	QDir dir(base_dir);
	if(!dir.mkpath("log"))
		return QString();
	if(!dir.cd("log"))
		return QString();

	return dir.absolutePath();
}

void CleanupLogDirectory(bool reserve_for_new_session)
{
	QString dir_str = GetLogBaseDir();
	if(dir_str.isEmpty())
		return;

	QDir dir(dir_str);
	static const QString date_format = "yyyy-MM-dd_HH-mm-ss-zzz";
	static const QString legacy_date_format = "yyyy-MM-dd_HH-mm-ss-zzzzzz";
	static const QRegularExpression session_log_regex("^chiaki_session_(.*)\\.log$");

	const QFileInfoList entries = dir.entryInfoList(QDir::Files | QDir::NoDotAndDotDot);
	if(entries.isEmpty())
		return;

	struct LogEntry
	{
		QFileInfo info;
		QDateTime timestamp;
		bool is_session_log = false;
		bool is_perf_csv = false;
	};

	QVector<LogEntry> logs;
	logs.reserve(entries.size());
	for(const QFileInfo &fi : entries)
	{
		const QString name = fi.fileName();
		const auto match = session_log_regex.match(name);
		const bool is_session = match.hasMatch();
		const bool is_perf = (name == QLatin1String("chiaki_perf_latest.csv"));
		if(!is_session && !is_perf && !name.endsWith(QLatin1String(".log"), Qt::CaseInsensitive))
			continue;

		QDateTime ts;
		if(is_session)
		{
			ts = QDateTime::fromString(match.captured(1), date_format);
			if(!ts.isValid())
				ts = QDateTime::fromString(match.captured(1), legacy_date_format);
		}
		if(!ts.isValid())
			ts = fi.lastModified();

		logs.push_back({ fi, ts, is_session, is_perf });
	}

	std::sort(logs.begin(), logs.end(), [](const LogEntry &a, const LogEntry &b) {
		return a.timestamp > b.timestamp;
	});

	const QDateTime cutoff = QDateTime::currentDateTime().addDays(-MAX_LOG_AGE_DAYS);
	const int max_session_keep = reserve_for_new_session ? qMax(1, KEEP_LOG_FILES_COUNT - 1) : KEEP_LOG_FILES_COUNT;

	int kept_session_logs = 0;
	qint64 total_bytes = 0;
	QVector<LogEntry> surviving;
	surviving.reserve(logs.size());

	for(const LogEntry &entry : logs)
	{
		bool remove_entry = false;
		if(entry.is_session_log)
		{
			if(kept_session_logs >= max_session_keep)
				remove_entry = true;
			else if(kept_session_logs > 0 && entry.timestamp.isValid() && entry.timestamp < cutoff)
				remove_entry = true;
		}
		else if(!entry.is_perf_csv && entry.timestamp.isValid() && entry.timestamp < cutoff)
		{
			remove_entry = true;
		}

		if(remove_entry)
		{
			dir.remove(entry.info.fileName());
		}
		else
		{
			if(entry.is_session_log)
				kept_session_logs++;
			total_bytes += entry.info.size();
			surviving.push_back(entry);
		}
	}

	// Enforce total directory size cap by removing oldest files first (keeping the newest file if possible)
	for(int i = surviving.size() - 1; i >= 1 && total_bytes > MAX_LOG_DIR_BYTES; --i)
	{
		const qint64 sz = surviving[i].info.size();
		if(dir.remove(surviving[i].info.fileName()))
			total_bytes -= sz;
	}
}

QString CreateLogFilename()
{
	static const QString date_format = "yyyy-MM-dd_HH-mm-ss-zzz";

	QString dir_str = GetLogBaseDir();
	if(dir_str.isEmpty())
		return QString();

	CleanupLogDirectory(true);

	QDir dir(dir_str);
	QString filename = "chiaki_session_" + QDateTime::currentDateTime().toString(date_format) + ".log";
	return dir.absoluteFilePath(filename);
}
