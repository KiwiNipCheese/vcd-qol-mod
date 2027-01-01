// Unzips mods before the game starts, so it needs no restart to see them.
// The game makes its list of files once, early on. This library is one of the game's own imports: Windows loads it before any of
// the game's code runs. Only plain file work happens here (Windows allows little else at this point). What can't be unzipped is
// left where it is: the mod loader looks again later, and tells the player why. Without this library (modern networking
// removed) the loader unzips the mods itself and restarts the game once, as before.
#pragma once
#include <stdio.h>
#include "../../loader/native/modsdir.h"
#include "../../loader/native/modzip.h"

static void UnzipAll()
{
	char exe[MAX_PATH] = {};
	GetModuleFileNameA(NULL, exe, MAX_PATH - 1);
	const char *name = strrchr(exe, '\\');
	if (_stricmp(name ? name + 1 : exe, "UDK.exe"))
		return;
	const std::string dir = ModsDir();
	std::vector<std::string> zips;
	WIN32_FIND_DATAA d;
	HANDLE h = FindFirstFileA((dir + "\\*.zip").c_str(), &d);
	if (h == INVALID_HANDLE_VALUE)
		return;
	do
	{
		size_t n = strlen(d.cFileName);			// "*.zip" also finds ".zipx" and the like
		if (!(d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && n > 4 && !_stricmp(d.cFileName + n - 4, ".zip"))
			zips.push_back(d.cFileName);
	}
	while (FindNextFileA(h, &d));
	FindClose(h);
	FILE *log = NULL;
	for (const std::string &z : zips)
	{
		modzip::Result r = modzip::Unpack(dir, z);
		if (!log)
			log = fopen((dir + "\\unzipped.log").c_str(), "w");
		if (log)
		{
			fprintf(log, "%s:", z.c_str());
			for (const std::string &id : r.Mods)
				fprintf(log, " %s", id.c_str());
			fprintf(log, "%s\n", r.Problem.empty() ? " unzipped before the game started" : (" " + r.Problem).c_str());
		}
	}
	if (log)
		fclose(log);
}

// Whatever goes wrong, the game still has to start.
static void UnzipModsEarly()
{
	__try { UnzipAll(); }
	__except (EXCEPTION_EXECUTE_HANDLER) {}
}
