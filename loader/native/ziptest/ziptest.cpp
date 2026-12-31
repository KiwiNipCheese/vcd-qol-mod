// ziptest.exe <mods folder> <zip name>: unpacks one zip the way the loader does and prints what came of it (ziptest.py uses this)
#include "../modzip.h"

int main(int argc, char **argv)
{
	if (argc < 3)
		return 2;
	modzip::Result r = modzip::Unpack(argv[1], argv[2]);
	for (const std::string &m : r.Mods)
		printf("MOD %s\n", m.c_str());
	printf("PROBLEM %s\n", r.Problem.c_str());
	return 0;
}
