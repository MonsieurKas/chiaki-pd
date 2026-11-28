#pragma once

#include <QThread>

#ifdef _WIN32
#include <windows.h>
#endif

/**
 * @brief RAII helper that registers the current thread with Windows MMCSS (avrt.dll)
 *        for glitch-free multimedia/game scheduling and reverts on scope exit.
 */
class WinMmcssGuard
{
public:
	explicit WinMmcssGuard(const wchar_t *task_name, int avrt_priority = 1)
	{
#ifdef _WIN32
		const AvrtApi &api = resolveAvrt();
		if(api.set_characteristics && task_name)
		{
			DWORD task_index = 0;
			handle_ = api.set_characteristics(task_name, &task_index);
			if(handle_ && api.set_priority)
				api.set_priority(handle_, avrt_priority);
		}
#else
		(void)task_name;
		(void)avrt_priority;
#endif
	}

	~WinMmcssGuard()
	{
#ifdef _WIN32
		if(handle_)
		{
			const AvrtApi &api = resolveAvrt();
			if(api.revert_characteristics)
				api.revert_characteristics(handle_);
		}
#endif
	}

	WinMmcssGuard(const WinMmcssGuard &) = delete;
	WinMmcssGuard &operator=(const WinMmcssGuard &) = delete;

private:
#ifdef _WIN32
	typedef HANDLE(WINAPI *AvSetMmThreadCharacteristicsWFn)(LPCWSTR, LPDWORD);
	typedef BOOL(WINAPI *AvSetMmThreadPriorityFn)(HANDLE, int);
	typedef BOOL(WINAPI *AvRevertMmThreadCharacteristicsFn)(HANDLE);

	struct AvrtApi
	{
		AvSetMmThreadCharacteristicsWFn set_characteristics = nullptr;
		AvSetMmThreadPriorityFn set_priority = nullptr;
		AvRevertMmThreadCharacteristicsFn revert_characteristics = nullptr;
	};

	static const AvrtApi &resolveAvrt()
	{
		static const AvrtApi api = []() {
			AvrtApi resolved;
			if(HMODULE mod = LoadLibraryW(L"avrt.dll"))
			{
				resolved.set_characteristics = reinterpret_cast<AvSetMmThreadCharacteristicsWFn>(
					reinterpret_cast<void *>(GetProcAddress(mod, "AvSetMmThreadCharacteristicsW")));
				resolved.set_priority = reinterpret_cast<AvSetMmThreadPriorityFn>(
					reinterpret_cast<void *>(GetProcAddress(mod, "AvSetMmThreadPriority")));
				resolved.revert_characteristics = reinterpret_cast<AvRevertMmThreadCharacteristicsFn>(
					reinterpret_cast<void *>(GetProcAddress(mod, "AvRevertMmThreadCharacteristics")));
			}
			return resolved;
		}();
		return api;
	}

	HANDLE handle_ = nullptr;
#endif
};

/**
 * @brief QThread subclass whose event loop runs under an active Windows MMCSS registration.
 */
class MmcssQThread final : public QThread
{
public:
	explicit MmcssQThread(const wchar_t *task_name, int avrt_priority = 1, QObject *parent = nullptr)
		: QThread(parent)
		, task_name_(task_name)
		, avrt_priority_(avrt_priority)
	{
	}

protected:
	void run() override
	{
		WinMmcssGuard guard(task_name_, avrt_priority_);
		QThread::run();
	}

private:
	const wchar_t *task_name_ = nullptr;
	int avrt_priority_ = 1;
};
