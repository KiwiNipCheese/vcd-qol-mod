// QoLNetStats: the bridge UnrealScript binds to (class QoLNetStats, DLLBind(QoLNetStats)), in
// Binaries\Win64\UserCode. It asks the game's Steam library for connection stats. With QoLSteamNet installed
// (modern networking) that library has QoLNet_Peer / QoLNet_Connect; without it every call returns -1, and the game
// simply shows less. Nothing here changes any connection.
//
// Only plain int arguments and int results: UDK's 64-bit DLLBind passed a garbage pointer for a fifth (stack)
// argument, which crashed the host, so every result is packed into the return value instead of written
// through out parameters.
//
// Since 1.3.0 it also switches the networking mode (QoLSteamNet.mode next to the game's steam_api64.dll, read by
// QoLSteamNet at startup) and restarts the game for the QoL tab: a small waiter (rundll32 running QoLRelaunch here)
// waits for this game to exit, then starts it again through Steam (if Steam started it, keeping the overlay and launch
// options) or with the same exe and command line.
#include <windows.h>
#include <shellapi.h>
#include <tlhelp32.h>
#include <stdint.h>
#include <stdio.h>
#include <wchar.h>

typedef int (*PFN_Peer)(uint64_t id, int *ping, int *quality, int *route);
typedef int (*PFN_Connect)(int *ms, int *ping, int *route);
typedef int (*PFN_Mode)();

static PFN_Peer s_peer;
static PFN_Connect s_connect;
static PFN_Mode s_mode;
static bool s_tried;
static HMODULE s_self;

static void Resolve()
{
	if (s_tried)
		return;
	s_tried = true;
	HMODULE api = GetModuleHandleW(L"steam_api64.dll");
	if (!api)
		return;
	s_peer = (PFN_Peer)GetProcAddress(api, "QoLNet_Peer");
	s_connect = (PFN_Connect)GetProcAddress(api, "QoLNet_Connect");
	s_mode = (PFN_Mode)GetProcAddress(api, "QoLNet_Mode");
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, LPVOID)
{
	if (reason == DLL_PROCESS_ATTACH)
	{
		s_self = inst;
		DisableThreadLibraryCalls(inst);
	}
	return TRUE;
}

// The folder of the game's steam_api64.dll (where QoLSteamNet reads its mode), with a trailing backslash.
static bool ApiDir(wchar_t *out, DWORD cap)
{
	HMODULE api = GetModuleHandleW(L"steam_api64.dll");
	if (!api || !GetModuleFileNameW(api, out, cap))
		return false;
	wchar_t *slash = wcsrchr(out, L'\\');
	if (!slash)
		return false;
	slash[1] = 0;
	return true;
}

// The networking mode this game started with: 0 modern, 1 old + relay, 2 old. -1 = the modern networking library
// (QoLSteamNet) isn't installed, so modes can't be switched.
extern "C" __declspec(dllexport) int QoLNetMode()
{
	Resolve();
	return s_mode ? s_mode() : -1;
}

// The mode the next start will use (what QoLSteamNet.mode / QoLSteamNet.off say). -1 = not installed.
extern "C" __declspec(dllexport) int QoLNetSavedMode()
{
	Resolve();
	wchar_t dir[MAX_PATH], path[MAX_PATH];
	if (!s_mode || !ApiDir(dir, MAX_PATH))
		return -1;
	swprintf(path, MAX_PATH, L"%lsQoLSteamNet.off", dir);
	if (GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)
		return 2;
	int mode = 0;
	swprintf(path, MAX_PATH, L"%lsQoLSteamNet.mode", dir);
	if (FILE *f = _wfopen(path, L"r"))
	{
		char word[32] = {};
		if (fscanf(f, "%31s", word) == 1)
			mode = _stricmp(word, "relay") == 0 ? 1 : (_stricmp(word, "old") == 0 ? 2 : 0);
		fclose(f);
	}
	return mode;
}

// Saves the mode for the next start (0 modern, 1 old + relay, 2 old). 1 = saved, 0 = failed or not installed.
extern "C" __declspec(dllexport) int QoLNetSetMode(int mode)
{
	Resolve();
	wchar_t dir[MAX_PATH], path[MAX_PATH];
	if (!s_mode || mode < 0 || mode > 2 || !ApiDir(dir, MAX_PATH))
		return 0;
	swprintf(path, MAX_PATH, L"%lsQoLSteamNet.mode", dir);
	FILE *f = _wfopen(path, L"w");
	if (!f)
		return 0;
	fputs(mode == 0 ? "modern\n" : (mode == 1 ? "relay\n" : "old\n"), f);
	fclose(f);
	swprintf(path, MAX_PATH, L"%lsQoLSteamNet.off", dir);
	DeleteFileW(path);		// the older switch would override the choice
	return 1;
}

// True when this process's parent is steam.exe (Steam launched the game).
static bool ParentIsSteam()
{
	DWORD me = GetCurrentProcessId(), parent = 0;
	HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
	if (snap == INVALID_HANDLE_VALUE)
		return false;
	PROCESSENTRY32W e = { sizeof(e) };
	for (BOOL more = Process32FirstW(snap, &e); more; more = Process32NextW(snap, &e))
		if (e.th32ProcessID == me)
		{
			parent = e.th32ParentProcessID;
			break;
		}
	bool steam = false;
	e.dwSize = sizeof(e);
	for (BOOL more = parent ? Process32FirstW(snap, &e) : FALSE; more; more = Process32NextW(snap, &e))
		if (e.th32ProcessID == parent)
		{
			steam = _wcsicmp(e.szExeFile, L"steam.exe") == 0;
			break;
		}
	CloseHandle(snap);
	return steam;
}

// Starts the waiter that restarts the game once this process has exited; the script quits the game right after.
// 1 = waiter started, 0 = not (then the script doesn't quit). The plan goes through a small file in %TEMP%: line 1 the
// process id, line 2 "steam:<appid>" or the working folder, line 3 the command line.
extern "C" __declspec(dllexport) int QoLRestartGame()
{
	wchar_t self[MAX_PATH], exe[MAX_PATH], temp[MAX_PATH], plan[MAX_PATH], sys[MAX_PATH], appid[32] = {};
	if (!s_self || !GetModuleFileNameW(s_self, self, MAX_PATH) || !GetModuleFileNameW(NULL, exe, MAX_PATH)
		|| !GetTempPathW(MAX_PATH, temp) || !GetSystemDirectoryW(sys, MAX_PATH))
		return 0;
	DWORD pid = GetCurrentProcessId();
	swprintf(plan, MAX_PATH, L"%lsQoLRelaunch_%lu.txt", temp, pid);
	FILE *f = _wfopen(plan, L"w, ccs=UTF-8");
	if (!f)
		return 0;
	// Through Steam only if Steam started this process (parent steam.exe). Not by the SteamGameId variable: Steam's
	// library sets that inside the game during startup however it was started, which made a separate copy of
	// the game restart as the Steam install.
	bool viaSteam = ParentIsSteam() && GetEnvironmentVariableW(L"SteamGameId", appid, 32) > 0 && appid[0] >= L'0' && appid[0] <= L'9';
	wchar_t *slash = wcsrchr(exe, L'\\');
	if (slash)
		*slash = 0;
	fwprintf(f, L"%lu\n", pid);
	if (viaSteam)
		fwprintf(f, L"steam:%ls\n", appid);
	else
		fwprintf(f, L"%ls\n", exe);
	fwprintf(f, L"%ls\n", GetCommandLineW());
	fclose(f);

	wchar_t cmd[3 * MAX_PATH + 64];
	swprintf(cmd, sizeof(cmd) / sizeof(cmd[0]), L"\"%ls\\rundll32.exe\" \"%ls\",QoLRelaunch %ls", sys, self, plan);
	STARTUPINFOW si = { sizeof(si) };
	PROCESS_INFORMATION pi = {};
	if (!CreateProcessW(NULL, cmd, NULL, NULL, FALSE, CREATE_NO_WINDOW | DETACHED_PROCESS, NULL, sys, &si, &pi))
	{
		DeleteFileW(plan);
		return 0;
	}
	CloseHandle(pi.hThread);
	CloseHandle(pi.hProcess);
	return 1;
}

// The waiter (rundll32 calls this with the plan file's path): waits up to 2 minutes for the game to exit, then starts
// it again. If the game hasn't exited by then it does nothing, so a stuck game is never doubled.
extern "C" __declspec(dllexport) void CALLBACK QoLRelaunchW(HWND, HINSTANCE, LPWSTR args, int)
{
	if (!args)
		return;
	wchar_t plan[MAX_PATH];
	wcsncpy(plan, args, MAX_PATH - 1);
	plan[MAX_PATH - 1] = 0;
	for (wchar_t *e = plan + wcslen(plan); e > plan && (e[-1] == L' ' || e[-1] == L'"'); )
		*--e = 0;
	FILE *f = _wfopen(plan, L"r, ccs=UTF-8");
	if (!f)
		return;
	static wchar_t line1[64], line2[2 * MAX_PATH], line3[8192];
	bool ok = fgetws(line1, 64, f) && fgetws(line2, 2 * MAX_PATH, f) && fgetws(line3, 8192, f);
	fclose(f);
	DeleteFileW(plan);
	if (!ok)
		return;
	wchar_t *lines[3] = { line1, line2, line3 };
	for (wchar_t *s : lines)
	{
		size_t n = wcslen(s);
		while (n && (s[n - 1] == L'\n' || s[n - 1] == L'\r'))
			s[--n] = 0;
	}
	DWORD pid = (DWORD)wcstoul(line1, NULL, 10);
	if (HANDLE h = OpenProcess(SYNCHRONIZE, FALSE, pid))
	{
		DWORD w = WaitForSingleObject(h, 120000);
		CloseHandle(h);
		if (w != WAIT_OBJECT_0)
			return;
	}
	Sleep(1500);	// let Steam see the game as closed
	if (wcsncmp(line2, L"steam:", 6) == 0)
	{
		wchar_t url[64];
		swprintf(url, 64, L"steam://rungameid/%ls", line2 + 6);
		ShellExecuteW(NULL, L"open", url, NULL, NULL, SW_SHOWNORMAL);
		return;
	}
	STARTUPINFOW si = { sizeof(si) };
	PROCESS_INFORMATION pi = {};
	if (CreateProcessW(NULL, line3, NULL, NULL, FALSE, 0, NULL, line2, &si, &pi))
	{
		CloseHandle(pi.hThread);
		CloseHandle(pi.hProcess);
	}
}

static int Clamp(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

// 1 when the modern networking library is installed and in use.
extern "C" __declspec(dllexport) int QoLNetAvailable()
{
	Resolve();
	if (!s_peer)
		return 0;
	int a = 0, b = 0, c = 0;
	return s_peer(0, &a, &b, &c) >= 0 ? 1 : 0;
}

// A player's connection (SteamID as two 32-bit halves, as UnrealScript stores it). -1 = not available; otherwise
// packed: bits 0-1 state (0 not connected yet, 1 connected, 2 failed), bits 2-3 route (1 direct, 2 relay),
// bits 4-10 quality % (0-100), bits 11-24 ping ms (0-16383).
extern "C" __declspec(dllexport) int QoLNetPeer(int lo, int hi)
{
	Resolve();
	if (!s_peer)
		return -1;
	int ping = 0, quality = 0, route = 0;
	uint64_t id = ((uint64_t)(uint32_t)hi << 32) | (uint32_t)lo;
	int state = s_peer(id, &ping, &quality, &route);
	if (state < 0)
		return -1;
	return Clamp(state, 0, 2) | (Clamp(route, 0, 3) << 2) | (Clamp(quality, 0, 100) << 4) | (Clamp(ping, 0, 16383) << 11);
}

// This player's connection attempt. -1 = not available; otherwise packed: bits 0-1 state (0 nothing sent, 1 reaching
// the host, 2 connected, 3 failed), bits 2-3 route (1 direct, 2 relay), bits 4-16 ping ms (0-8191),
// bits 17-29 time since the first packet in tenths of a second (0-8191).
extern "C" __declspec(dllexport) int QoLNetConnect()
{
	Resolve();
	if (!s_connect)
		return -1;
	int ms = 0, ping = 0, route = 0;
	int state = s_connect(&ms, &ping, &route);
	if (state < 0)
		return -1;
	return Clamp(state, 0, 3) | (Clamp(route, 0, 3) << 2) | (Clamp(ping, 0, 8191) << 4) | (Clamp(ms / 100, 0, 8191) << 17);
}
