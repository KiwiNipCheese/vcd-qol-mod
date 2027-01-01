// The mods folder: Mods in the game's main folder, or -ModsFolder=... on the command line (for testing).
// Shared by the loader (qolrouter.cpp) and the part that unzips mods before the game starts (networking/QoLSteamNet/earlyzip.h).
#pragma once
#include <windows.h>
#include <string.h>
#include <string>

inline std::string ModsDir()
{
	static std::string dir;
	if (dir.empty())
	{
		const char *cl = GetCommandLineA(), *key = "-ModsFolder=";
		if (const char *p = strstr(cl, key))
		{
			p += strlen(key);
			char end = *p == '"' ? *p++ : ' ';
			while (*p && *p != end)
				dir += *p++;
		}
		else
		{
			char b[MAX_PATH] = {};
			GetModuleFileNameA(NULL, b, MAX_PATH - 1);
			dir = b;
			for (int i = 0; i < 3; i++)			// Binaries\Win64\UDK.exe
				dir.resize(dir.rfind('\\') == std::string::npos ? 0 : dir.rfind('\\'));
			dir += "\\Mods";
		}
	}
	return dir;
}
