// QoLRouter: sends calls to a game script function to a mod's function instead, and finds the installed mods (mod.txt files).
#include <windows.h>
#include <shellapi.h>
#include <stdint.h>
#include <stdio.h>
#include <stdarg.h>
#include <string>
#include <vector>
#include <algorithm>
#include <share.h>
#include "modzip.h"
#include "modsdir.h"

typedef uint8_t u8;
struct Arr { u8 *Data; int Num, Max; };

static FILE *s_log;

static Arr *G_Obj, *G_Name;

static thread_local bool s_probing;		// a bad read in Rd is expected, not a crash
static bool Rd(const void *p, void *o, size_t n)
{
	bool ok = true;
	s_probing = true;
	__try { memcpy(o, p, n); }
	__except (EXCEPTION_EXECUTE_HANDLER) { ok = false; }
	s_probing = false;
	return ok;
}

template <class T> static T At(const void *p, T d = T())
{
	T v;
	return Rd(p, &v, sizeof v) ? v : d;
}

static void Log(const char *f, ...)
{
	va_list a;
	va_start(a, f);
	if (s_log)
	{
		vfprintf(s_log, f, a);
		fputc('\n', s_log);
		fflush(s_log);
	}
	va_end(a);
}

static void OpenLog()
{
	if (!s_log)
		s_log = _fsopen((ModsDir() + "\\loader.log").c_str(), "w", _SH_DENYNO);
}

static void Hex(const char *t, const void *p, int n)
{
	std::string s;
	char b[8];
	for (int i = 0; i < n; i++)
	{
		u8 c;
		if (!Rd((const u8 *)p + i, &c, 1))
			break;
		if (i && !(i & 7))
			s += ' ';
		sprintf(b, "%02x", c);
		s += b;
	}
	Log("HEX %s %p %s", t, p, s.c_str());
}

static void FindTables()
{
	u8 *base = (u8 *)GetModuleHandleW(NULL);
	IMAGE_NT_HEADERS *nt = (IMAGE_NT_HEADERS *)(base + ((IMAGE_DOS_HEADER *)base)->e_lfanew);
	IMAGE_SECTION_HEADER *s = IMAGE_FIRST_SECTION(nt);
	for (int k = 0; k < nt->FileHeader.NumberOfSections; k++)
	{
		if (memcmp(s[k].Name, ".data\0", 6))
			continue;
		for (u8 *p = base + s[k].VirtualAddress, *e = p + s[k].Misc.VirtualSize - 16; p < e; p += 8)
		{
			Arr a = At<Arr>(p);
			if ((uintptr_t)a.Data < 0x10000 || (uintptr_t)a.Data > 0x7fffffffffff || a.Num < 5000 || a.Num > 4000000
				|| a.Max < a.Num || a.Max > 8000000)
				continue;
			// the object table: entry i is an object that says "I am number i" (at whichever offset this build uses)
			for (int off = 8; off < 0x60; off += 4)
			{
				int hit = 0, seen = 0;
				for (int i = 100; i < 5000 && seen < 200; i += 23)
				{
					u8 *o = At<u8 *>(a.Data + 8 * i);
					if (!o)
						continue;
					seen++;
					if (At<int>(o + off, -1) == i)
						hit++;
				}
				if (seen < 50)
					break;
				if (hit * 10 > seen * 9)
				{
					Log("OBJECTS rva %llx num %d max %d index at %x hit %d/%d", (unsigned long long)(p - base), a.Num, a.Max, off, hit, seen);
					if (!G_Obj)
						G_Obj = (Arr *)p;
					break;
				}
			}
			// any big table of pointers, for a look when nothing matched
			if (At<u8 *>(a.Data + 800) && a.Num > 20000)
				Log("TABLE rva %llx num %d max %d", (unsigned long long)(p - base), a.Num, a.Max);
			// the name table: entry 0 is "None"
			u8 *n0 = At<u8 *>(a.Data);
			char buf[64] = {};
			if (n0 && Rd(n0, buf, 48))
				for (int q = 4; q < 34; q++)
					if (!memcmp(buf + q, "None", 5) || !memcmp(buf + q, L"None", 10))
					{
						Log("NAMES rva %llx num %d text at %d", (unsigned long long)(p - base), a.Num, q);
						if (!G_Name)
							G_Name = (Arr *)p;
						break;
					}
		}
	}
}

// ---- objects (offsets measured in this engine build: UDK.exe 1.0.8767, 64-bit)
enum { O_Index = 0x38, O_Outer = 0x40, O_Name = 0x48, O_Class = 0x50 };

static std::string NameOf(const u8 *o)
{
	int n = At<int>(o + O_Name, -1), k = At<int>(o + O_Name + 4);
	if (n < 0 || !G_Name || n >= G_Name->Num)
		return "?";
	u8 *e = At<u8 *>(G_Name->Data + 8 * (size_t)n);
	char b[256] = {};
	if (!e || !Rd(e + 20, b, 128))
		return "?";
	std::string s;
	if (At<int>(e + 8) & 1)
		for (int i = 0; i < 120 && *(wchar_t *)(b + i); i += 2)
			s += (char)*(wchar_t *)(b + i);
	else
		s = b;
	if (k > 0)
		s += "_" + std::to_string(k - 1);
	return s;
}

static bool IsObj(const u8 *o)
{
	if ((uintptr_t)o < 0x10000 || ((uintptr_t)o & 7))
		return false;
	int i = At<int>(o + O_Index, -1);
	return i >= 0 && i < G_Obj->Num && At<u8 *>(G_Obj->Data + 8 * (size_t)i) == o;
}

static std::string PathOf(const u8 *o)
{
	std::string s = NameOf(o);
	for (o = At<u8 *>(o + O_Outer); IsObj(o); o = At<u8 *>(o + O_Outer))
		s = NameOf(o) + "." + s;
	return s;
}

static u8 *Find(const char *path, const char *cls)
{
	const char *last = strrchr(path, '.');
	last = last ? last + 1 : path;
	for (int i = 0; i < G_Obj->Num; i++)
	{
		u8 *o = At<u8 *>(G_Obj->Data + 8 * (size_t)i);
		if (o && !_stricmp(NameOf(o).c_str(), last) && !_stricmp(PathOf(o).c_str(), path)
			&& (!cls || NameOf(At<u8 *>(o + O_Class)) == cls))
			return o;
	}
	return NULL;
}

static void Describe(const char *path, int from, int size)
{
	u8 *o = Find(path, NULL);
	Log("== %s %p class %s", path, o, o ? NameOf(At<u8 *>(o + O_Class)).c_str() : "-");
	if (!o)
		return;
	for (int k = from; k < size; k += 8)
	{
		uint64_t v = At<uint64_t>(o + k);
		std::string note;
		if (IsObj((u8 *)v))
			note = NameOf(At<u8 *>((u8 *)v + O_Class)) + " " + PathOf((u8 *)v);
		Log("  +%03x %016llx  %d %d  %s", k, (unsigned long long)v, (int)v, (int)(v >> 32), note.c_str());
	}
}

// ---- fields, UStruct, UFunction and UProperty (same build)
enum { F_Next = 0x60, F_Super = 0x78, F_Children = 0x80, F_PropSize = 0x88, F_Script = 0x8c, F_RefLink = 0xa8, F_PropLink = 0xb0,
	F_CtorLink = 0xb8, F_ObjRefs = 0xc0, F_Flags = 0xd0, F_iNative = 0xd4, F_NumParms = 0xe9, F_ParmsSize = 0xea, F_FirstInit = 0xf0,
	F_Func = 0xf8, P_Dim = 0x68, P_Size = 0x6c, P_Flags = 0x70, P_Offset = 0x8c, P_Type = 0xa8 };
enum { FUNC_Final = 1, FUNC_Native = 0x400, FUNC_Static = 0x2000, CPF_Optional = 0x10, CPF_Parm = 0x80, CPF_Out = 0x100, CPF_Return = 0x400 };

// What makes up a function's body: code, locals and the object references the garbage collector follows.
static const struct { int At, Size; } BODY[] = { { F_PropSize, 4 }, { F_Script, 16 }, { F_RefLink, 24 }, { F_ObjRefs, 16 }, { F_FirstInit, 8 } };

static void *s_script;			// the engine's entry point for every ordinary script function
static std::string s_why;

static bool Init()
{
	static bool tried;
	if (!tried)
	{
		tried = true;
		OpenLog();
		FindTables();
		// A function that is certainly plain script: any other entry point is built into the engine.
		if (G_Obj && G_Name)
			if (u8 *f = Find("Core.Commandlet.Main", "Function"))
				Log("Commandlet.Main entry %p", At<void *>(f + F_Func));
		if (G_Obj && G_Name)
			for (const char *n : { "VisceraGame.QoLRouter.PlainScript", "QoLRouter.QoLRouter.PlainScript" })
				if (u8 *f = s_script ? NULL : Find(n, "Function"))
					s_script = At<void *>(f + F_Func);
		Log("ready: objects %p names %p script entry %p", G_Obj, G_Name, s_script);
	}
	return G_Obj && G_Name && s_script;
}

static bool Fail(const std::string &why)
{
	s_why = why;
	Log("REFUSED: %s", why.c_str());
	return false;
}

// Text goes both ways as numbers, four letters each: this engine cuts the pointers of string arguments in half.
static std::string s_text[4];		// 0 the game's function, 1 the mod's, 2 a line for the log

extern "C" __declspec(dllexport) int QoLText(int Slot, int Chars)
{
	std::string &s = s_text[Slot & 3];
	if (!Chars)
		s.clear();
	for (unsigned c = (unsigned)Chars; c && s.size() < 500; c >>= 8)
		s += (char)(c & 255);
	return (int)s.size();
}

// Why the last route was refused, letters 4*Part to 4*Part+3; 0 at the end.
extern "C" __declspec(dllexport) int QoLWhy(int Part)
{
	unsigned r = 0;
	for (int k = 3; k >= 0; k--)
	{
		size_t i = 4 * (size_t)Part + k;
		r = r << 8 | (i < s_why.size() ? (u8)s_why[i] : 0);
	}
	return (int)r;
}
static u8 *ClassOf(u8 *f)		// the class (not the state) a function is in
{
	u8 *o = At<u8 *>(f + O_Outer);
	while (IsObj(o) && NameOf(At<u8 *>(o + O_Class)) != "Class")
		o = At<u8 *>(o + O_Outer);
	return IsObj(o) ? o : NULL;
}

// "float Clean", "the result, int"
static std::string Kind(u8 *p)
{
	std::string k = NameOf(At<u8 *>(p + O_Class));
	uint64_t f = At<uint64_t>(p + P_Flags);
	if (k.size() > 8)
		k.resize(k.size() - 8);		// ...Property
	return (f & CPF_Return) ? "missing (that's where the result, " + k + ", is)" : std::string((f & CPF_Optional) ? "optional " : "") + ((f & CPF_Out) ? "out " : "") + k + " " + NameOf(p);
}

static bool SameParams(u8 *a, u8 *b)
{
	const uint64_t mask = CPF_Optional | CPF_Parm | CPF_Out | CPF_Return;
	u8 *p = At<u8 *>(a + F_Children), *q = At<u8 *>(b + F_Children);
	for (int n = 1;; n++, p = At<u8 *>(p + F_Next), q = At<u8 *>(q + F_Next))
	{
		bool x = IsObj(p) && (At<uint64_t>(p + P_Flags) & CPF_Parm), y = IsObj(q) && (At<uint64_t>(q + P_Flags) & CPF_Parm);
		if (!x && !y)
			break;
		if (x != y)
			return Fail("it takes a different number of parameters");
		if (At<u8 *>(p + O_Class) != At<u8 *>(q + O_Class) || At<int>(p + P_Dim) != At<int>(q + P_Dim)
			|| At<int>(p + P_Size) != At<int>(q + P_Size) || At<int>(p + P_Offset) != At<int>(q + P_Offset)
			|| ((At<uint64_t>(p + P_Flags) ^ At<uint64_t>(q + P_Flags)) & mask))
			return Fail("parameter " + std::to_string(n) + " is " + Kind(q) + ", but the game's is " + Kind(p));
		std::string k = NameOf(At<u8 *>(p + O_Class));
		if ((k == "StructProperty" || k == "ObjectProperty" || k == "ClassProperty" || k == "InterfaceProperty")
			&& At<u8 *>(p + P_Type) != At<u8 *>(q + P_Type))
			return Fail("parameter " + std::to_string(n) + " (" + NameOf(q) + ") is a different type than " + NameOf(p));
	}
	if (At<uint16_t>(a + F_ParmsSize) != At<uint16_t>(b + F_ParmsSize) || At<u8>(a + F_NumParms) != At<u8>(b + F_NumParms))
		return Fail("its parameters take up a different amount of space");
	return true;
}

// Does a class that c extends have a function with k's name?
static bool Inherits(u8 *c, u8 *k)
{
	for (c = At<u8 *>(c + F_Super); IsObj(c); c = At<u8 *>(c + F_Super))
		for (u8 *i = At<u8 *>(c + F_Children); IsObj(i); i = At<u8 *>(i + F_Next))
			if (At<uint64_t>(i + O_Name) == At<uint64_t>(k + O_Name) && NameOf(At<u8 *>(i + O_Class)) == "Function")
				return true;
	return false;
}

static bool Check(u8 *target, u8 *with, const std::string &tn, const std::string &wn)
{
	if (!target)
	{
		// inherited? say from where
		size_t d = tn.rfind('.');
		u8 *c = d == std::string::npos ? NULL : Find(tn.substr(0, d).c_str(), "Class");
		for (c = c ? At<u8 *>(c + F_Super) : NULL; IsObj(c); c = At<u8 *>(c + F_Super))
			if (Find((PathOf(c) + tn.substr(d)).c_str(), "Function"))
				return Fail(tn + " is inherited: change " + PathOf(c) + tn.substr(d) + " (that affects everything that uses it)");
		return Fail("there is no function " + tn);
	}
	if (!with)
		return Fail("there is no function " + wn);
	if (target == with)
		return Fail("a function can't replace itself");
	u8 *two[] = { target, with };
	for (u8 *f : two)
		if (At<void *>(f + F_Func) != s_script || (At<uint32_t>(f + F_Flags) & FUNC_Native) || At<uint16_t>(f + F_iNative))
			return Fail(PathOf(f) + " is built into the engine, not script");
	if ((At<uint32_t>(target + F_Flags) ^ At<uint32_t>(with + F_Flags)) & FUNC_Static)
		return Fail("one is static and the other isn't");
	u8 *tc = ClassOf(target), *wc = ClassOf(with), *c = wc;
	while (IsObj(c) && c != tc)
		c = At<u8 *>(c + F_Super);
	if (!tc || c != tc)
		return Fail(NameOf(wc) + " must extend " + NameOf(tc));
	if (!(At<uint32_t>(target + F_Flags) & FUNC_Static) && At<int>(tc + F_PropSize) != At<int>(wc + F_PropSize))
		return Fail(NameOf(wc) + " adds its own variables, which existing " + NameOf(tc) + " objects don't have");
	// Functions the game's class doesn't have can't be found on the game's own objects (the engine stops the game then),
	// unless the call names them directly: final or static.
	for (u8 *k = At<u8 *>(wc + F_Children); IsObj(k); k = At<u8 *>(k + F_Next))
		if (NameOf(At<u8 *>(k + O_Class)) == "Function" && !(At<uint32_t>(k + F_Flags) & (FUNC_Final | FUNC_Static)) && !Inherits(wc, k))
			return Fail(NameOf(wc) + "." + NameOf(k) + " is a new function: make it final or static, or the game's objects can't find it");
	return SameParams(target, with);
}

// ---- keeping mod classes in memory: the engine removes objects nothing refers to, unless they carry the "root" flag.
enum { O_ObjFlags = 0x10 };
static const uint64_t RF_Root = 0x4000, RF_Initialized = 0x100000;

// Are the flags where we think they are in this build? Every finished object is "initialized"; the transient package is
// always a root; and the engine's own startup packages are, but not everything.
static bool RootFlagKnown()
{
	static int known = -1;
	if (known < 0)
	{
		int root = 0, init = 0, n = 0;
		for (int i = 0; i < G_Obj->Num; i++)
			if (u8 *o = At<u8 *>(G_Obj->Data + 8 * (size_t)i))
			{
				uint64_t f = At<uint64_t>(o + O_ObjFlags);
				n++, root += (f & RF_Root) != 0, init += (f & RF_Initialized) != 0;
			}
		u8 *t = Find("Transient", "Package");
		uint64_t tf = t ? At<uint64_t>(t + O_ObjFlags) : 0;
		known = (tf & RF_Root) && root < n - n / 20 && init > n - n / 20;
		Log("flags: transient package %llx; of %d objects %d are roots, %d initialized: %s", (unsigned long long)tf, n, root, init, known ? "ok" : "NOT AS EXPECTED");
	}
	return known == 1;
}

// The log shows a mod class's flags before: freshly loaded, it isn't a root yet.
static bool Keep(u8 *o)
{
	static std::vector<u8 *> kept;
	if (std::find(kept.begin(), kept.end(), o) != kept.end())
		return true;
	if (!RootFlagKnown())
		return false;
	uint64_t &f = *(uint64_t *)(o + O_ObjFlags);
	Log("keep %s (flags %llx)", PathOf(o).c_str(), (unsigned long long)f);
	f |= RF_Root;
	kept.push_back(o);
	return true;
}

struct Route { u8 *Target, *With; };
static std::vector<Route> s_routes;

// Every mention of `from` in f's code becomes `to` (both are addresses of parameters).
static void Rename(u8 *f, u8 *from, u8 *to)
{
	Arr a = At<Arr>(f + F_Script);
	for (int i = 0; i + 8 <= a.Num; i++)
		if (*(u8 *UNALIGNED *)(a.Data + i) == from)
		{
			*(u8 *UNALIGNED *)(a.Data + i) = to;
			i += 7;
		}
}

// Exchanges the bodies of two functions with the same parameters. The parameters themselves stay where they are: the
// engine finds "out" parameters by which parameter it is, so the moved code must name those of its new place.
static void SwapBodies(u8 *a, u8 *b)
{
	for (auto &r : BODY)
	{
		u8 t[32];
		memcpy(t, a + r.At, r.Size);
		memcpy(a + r.At, b + r.At, r.Size);
		memcpy(b + r.At, t, r.Size);
	}
	u8 *p = At<u8 *>(a + F_Children), *q = At<u8 *>(b + F_Children);
	while (IsObj(p) && IsObj(q) && (At<uint64_t>(p + P_Flags) & At<uint64_t>(q + P_Flags) & CPF_Parm))
	{
		Rename(a, q, p);
		Rename(b, p, q);
		p = At<u8 *>(p + F_Next);
		q = At<u8 *>(q + F_Next);
	}
}
// In `f`'s code, calls to `from` become calls to `to` (EX_FinalFunction 0x1c + the function's address).
static int Repoint(u8 *f, u8 *from, u8 *to)
{
	Arr a = At<Arr>(f + F_Script);
	int n = 0;
	for (int i = 1; i + 8 <= a.Num; i++)
		if (a.Data[i - 1] == 0x1c && *(u8 *UNALIGNED *)(a.Data + i) == from)
		{
			*(u8 *UNALIGNED *)(a.Data + i) = to;
			n++;
		}
	return n;
}

// 1 = routed. After this the game's function runs the mod's code, and the mod's own function object holds what was
// there before (the original, or the mod that came earlier), which is where the mod's "super" call now goes.
extern "C" __declspec(dllexport) int QoLRouteNow()
{
	std::string tn = s_text[0], wn = s_text[1];
	s_why = "";
	if (!Init())
	{
		s_why = "this isn't the engine build the router knows";
		return 0;
	}
	Log("route %s -> %s", tn.c_str(), wn.c_str());
	u8 *t = Find(tn.c_str(), "Function"), *w = Find(wn.c_str(), "Function");
	for (Route &r : s_routes)
		if (r.With == w)
			return Fail(wn + " is already in use") ? 1 : 0;
	if (!Check(t, w, tn, wn))
		return 0;
	if (!Keep(ClassOf(w)))
		return Fail("can't keep mods in memory in this build of the engine") ? 1 : 0;
	SwapBodies(t, w);
	int n = Repoint(t, t, w);
	s_routes.push_back({ t, w });
	Log("  ok, %d call(s) to the original%s", n, n ? "" : " (it replaces it completely)");
	return n ? 1 : 2;
}

// Keeps the class named in text slot 1 in memory. 1 = done.
extern "C" __declspec(dllexport) int QoLKeep()
{
	u8 *c = Init() ? Find(s_text[1].c_str(), "Class") : NULL;
	return c && Keep(c);
}

// Puts everything back, last one first.
static int Unroute(int max)
{
	int n = 0;
	for (; n < max && !s_routes.empty(); s_routes.pop_back(), n++)
	{
		Route r = s_routes.back();
		Repoint(r.Target, r.With, r.Target);
		SwapBodies(r.Target, r.With);
	}
	Log("unrouted %d", n);
	return n;
}

extern "C" __declspec(dllexport) int QoLUnrouteAll()
{
	return Unroute(1 << 30);
}

// Only the last Count: a mod that can't load completely is taken out again before the next one loads.
extern "C" __declspec(dllexport) int QoLUnrouteLast(int Count)
{
	return Unroute(Count);
}

// ---- the installed mods: one folder each in the mods folder, with a mod.txt
struct Mod
{
	std::string Id, Name, Version, Author, About, Main;
	std::string Problem;							// why it can't load, known before trying ("" = fine)
	std::string Dir;								// where it is, under the mods folder
	bool Everyone;									// all players need it (the default)
	std::vector<std::string> After;
	std::vector<std::pair<std::string, std::string>> Replace;
};
static std::vector<Mod> s_mods;
static int s_unpacked;								// mods that came out of zips at this start: the game only sees them after a restart

static std::string Trim(std::string s)
{
	for (char &ch : s)
		if ((u8)ch > 126 || ((u8)ch < 32 && ch != '\t'))
			ch = ch == '\r' || ch == '\n' ? ' ' : '?';
	size_t a = s.find_first_not_of(" \t"), b = s.find_last_not_of(" \t");
	return a == std::string::npos ? "" : s.substr(a, b - a + 1);
}

static bool ReadMod(const std::string &dir, const std::string &id, Mod &m)
{
	FILE *f = fopen((dir + "\\mod.txt").c_str(), "rb");
	if (!f)
		return false;
	m.Id = m.Name = id;
	m.Everyone = true;
	char line[1024];
	for (int n = 1; fgets(line, sizeof line, f); n++)
	{
		char *l = line;
		if (n == 1 && !memcmp(l, "\xEF\xBB\xBF", 3))		// saved as UTF-8 by Notepad
			l += 3;
		std::string s = Trim(l);
		size_t e = s.find('=');
		if (s.empty() || s[0] == '#' || s[0] == ';')
			continue;
		std::string k = Trim(s.substr(0, e)), v = e == std::string::npos ? "" : Trim(s.substr(e + 1));
		if (!_stricmp(k.c_str(), "Name"))			m.Name = v;
		else if (!_stricmp(k.c_str(), "Version"))	m.Version = v;
		else if (!_stricmp(k.c_str(), "Author"))	m.Author = v;
		else if (!_stricmp(k.c_str(), "About"))		m.About = v;
		else if (!_stricmp(k.c_str(), "Main"))		m.Main = v;
		else if (!_stricmp(k.c_str(), "Everyone"))	m.Everyone = _stricmp(v.c_str(), "no") != 0;
		else if (!_stricmp(k.c_str(), "After"))		m.After.push_back(v);
		else if (!_stricmp(k.c_str(), "Replace") && v.find("->") != std::string::npos)
			m.Replace.push_back({ Trim(v.substr(0, v.find("->"))), Trim(v.substr(v.find("->") + 2)) });
		else
			Log("%s\\mod.txt line %d isn't understood: %s", id.c_str(), n, s.c_str());
	}
	fclose(f);
	return true;
}

static bool EndsWith(const std::string &s, const char *e)
{
	size_t n = strlen(e);
	return s.size() > n && !_stricmp(s.c_str() + s.size() - n, e);
}

static std::vector<WIN32_FIND_DATAA> ListDir(const std::string &dir)
{
	std::vector<WIN32_FIND_DATAA> v;
	WIN32_FIND_DATAA d;
	HANDLE h = FindFirstFileA((dir + "\\*").c_str(), &d);
	if (h != INVALID_HANDLE_VALUE)
	{
		do
			if (d.cFileName[0] != '.')
				v.push_back(d);
		while (FindNextFileA(h, &d));
		FindClose(h);
	}
	return v;
}

// A line on the QoL page for a file that isn't a working mod.
static Mod NotAMod(const std::string &file, const std::string &why)
{
	Mod m;
	m.Id = m.Name = m.Dir = Trim(file);
	m.Everyone = false;
	m.Problem = why;
	Log("%s: %s", m.Id.c_str(), why.c_str());
	return m;
}

// How many mods were unzipped at this start.
extern "C" __declspec(dllexport) int QoLModUnpacked()
{
	return s_unpacked;
}

// Reads every mod.txt. Alphabetical by folder, but a mod comes after the ones its After= lines name. Returns how many.
extern "C" __declspec(dllexport) int QoLModScan()
{
	OpenLog();
	s_mods.clear();
	std::vector<Mod> in;
	std::vector<std::string> fresh;
	const std::string dir = ModsDir();
	s_unpacked = 0;
	for (const WIN32_FIND_DATAA &d : ListDir(dir))
	{
		std::string f = d.cFileName;
		if (d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
			continue;
		if (EndsWith(f, ".rar") || EndsWith(f, ".7z"))
			in.push_back(NotAMod(f, "The loader can only open .zip files. Unpack this one yourself."));
		if (!EndsWith(f, ".zip"))
			continue;
		modzip::Result r = modzip::Unpack(dir, f);
		if (!r.Problem.empty())
			in.push_back(NotAMod(f, r.Problem));
		for (const std::string &id : r.Mods)
		{
			Log("unzipped %s from %s", id.c_str(), f.c_str());
			fresh.push_back(id);
			s_unpacked++;
		}
	}
	for (const WIN32_FIND_DATAA &d : ListDir(dir))
	{
		std::string f = d.cFileName;
		if (!(d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) || !_stricmp(d.cFileName, "Unpacked zips"))
			continue;
		Mod m;
		if (ReadMod(dir + "\\" + f, f, m))
		{
			m.Dir = f;
			in.push_back(m);
			continue;
		}
		// "Extract All" puts the mod's folder inside another one: the game finds the files there too
		for (const WIN32_FIND_DATAA &e : ListDir(dir + "\\" + f))
		{
			Mod q;
			if ((e.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && ReadMod(dir + "\\" + f + "\\" + e.cFileName, e.cFileName, q))
			{
				q.Dir = f + "\\" + e.cFileName;
				in.push_back(q);
			}
		}
	}
	for (size_t i = 0; i < in.size(); i++)
	{
		if (in[i].Problem.empty() && std::find_if(fresh.begin(), fresh.end(), [&](const std::string &x) { return !_stricmp(x.c_str(), in[i].Dir.c_str()); }) != fresh.end())
			in[i].Problem = "Just unzipped. Restart the game to use it.";
		for (size_t k = 0; k < i; k++)
			if (in[i].Problem.empty() && !_stricmp(in[i].Id.c_str(), in[k].Id.c_str()))
			{
				in[i].Problem = "It's there twice, in Mods\\" + in[k].Dir + " and Mods\\" + in[i].Dir + ". Delete one.";
				Log("%s: %s", in[i].Id.c_str(), in[i].Problem.c_str());
			}
	}
	std::sort(in.begin(), in.end(), [](const Mod &a, const Mod &b) { return _stricmp(a.Id.c_str(), b.Id.c_str()) < 0; });
	while (!in.empty())
	{
		size_t pick = in.size();
		for (size_t i = 0; i < in.size() && pick == in.size(); i++)
		{
			bool wait = false;
			for (const std::string &a : in[i].After)
				for (size_t k = 0; k < in.size(); k++)
					wait |= k != i && !_stricmp(in[k].Id.c_str(), a.c_str());
			if (!wait)
				pick = i;
		}
		if (pick == in.size())
		{
			Log("these mods all want to come after each other; using alphabetical order from %s on", in[0].Id.c_str());
			pick = 0;
		}
		s_mods.push_back(in[pick]);
		in.erase(in.begin() + pick);
	}
	for (Mod &m : s_mods)
		Log("found %s: %s %s, changes %d function(s)", m.Id.c_str(), m.Name.c_str(), m.Version.c_str(), (int)m.Replace.size());
	return (int)s_mods.size();
}

// ---- mods dragged onto the game's window
// Windows hands the files to the window's message function, which runs on the game's own thread between two frames. The script
// asks once per frame what came of it (QoLDropped), and shows it.
static HWND s_window;
static WNDPROC s_windowProc;
static std::string s_dropText;						// what to tell the player, a line per file
static int s_dropKind;								// 0 nothing, 1 only problems, 2 something was added: restart to use it

static std::string Plain(const wchar_t *w)			// letters the loader's file functions can't use become _
{
	std::string s;
	for (; *w; w++)
		s += *w < 32 || *w > 126 ? '_' : (char)*w;
	return s;
}

static void DropFile(const wchar_t *from)
{
	const wchar_t *slash = wcsrchr(from, L'\\');
	std::string name = Plain(slash ? slash + 1 : from), why, added;
	const std::string dir = ModsDir(), to = dir + "\\" + name;
	DWORD a = GetFileAttributesW(from);
	wchar_t wide[1024] = {};
	MultiByteToWideChar(CP_ACP, 0, to.c_str(), -1, wide, 1023);
	if (a == INVALID_FILE_ATTRIBUTES)
		why = "It can't be read.";
	else if (a & FILE_ATTRIBUTE_DIRECTORY)
		why = "That's a folder. Drop the mod's .zip here, or put the folder in Mods yourself.";
	else if (EndsWith(name, ".rar") || EndsWith(name, ".7z"))
		why = "The loader can only open .zip files. Unpack this one yourself.";
	else if (!EndsWith(name, ".zip"))
		why = "That isn't a .zip.";
	else if (to.size() > 240)
		why = "Its name is too long.";
	else if (modzip::Exists(to))
		why = "A zip with that name is already waiting in the Mods folder. Restart the game to use it.";
	else
	{
		CreateDirectoryA(dir.c_str(), NULL);
		if (!CopyFileW(from, wide, TRUE))
			why = "It can't be copied to the Mods folder. Is the disk full?";
		else
		{
			SetFileAttributesA(to.c_str(), FILE_ATTRIBUTE_NORMAL);
			modzip::Result p = modzip::Peek(to);
			why = p.Problem;
			bool had = false;
			for (const std::string &id : p.Mods)
			{
				had |= modzip::Exists(dir + "\\" + (id.empty() ? name.substr(0, name.size() - 4) : id));
				added += (added.empty() ? "" : ", ") + Trim(id.empty() ? name.substr(0, name.size() - 4) : id);
			}
			// A new mod is unpacked now, so one restart is enough. A newer version of one that may be running waits for the next start.
			if (why.empty() && !had)
				why = modzip::Unpack(dir, name).Problem;
			if (!why.empty())
				DeleteFileA(to.c_str());			// our copy; the player's own file stays where it was
			else
				added += had ? " (new version)" : "";
		}
	}
	Log("dropped %s: %s", name.c_str(), why.empty() ? added.c_str() : why.c_str());
	s_dropText += (s_dropText.empty() ? "" : "\n") + (why.empty() ? "Added: " + added : name.substr(0, 60) + ": " + why);
	s_dropKind = why.empty() ? 2 : s_dropKind ? s_dropKind : 1;
}

static LRESULT CALLBACK OnWindow(HWND w, UINT msg, WPARAM wp, LPARAM lp)
{
	if (msg == WM_DROPFILES)
	{
		HDROP d = (HDROP)wp;
		OpenLog();
		for (UINT i = 0, n = DragQueryFileW(d, 0xFFFFFFFF, NULL, 0); i < n && i < 10; i++)
		{
			wchar_t f[1024] = {};
			if (DragQueryFileW(d, i, f, 1023))
				DropFile(f);
		}
		DragFinish(d);
		SetForegroundWindow(w);
		return 0;
	}
	WNDPROC was = s_windowProc;
	if (msg == WM_NCDESTROY)						// the window goes: give it its own function back
	{
		if (IsWindowUnicode(w))
			SetWindowLongPtrW(w, GWLP_WNDPROC, (LONG_PTR)was);
		else
			SetWindowLongPtrA(w, GWLP_WNDPROC, (LONG_PTR)was);
		s_window = NULL;
	}
	return IsWindowUnicode(w) ? CallWindowProcW(was, w, msg, wp, lp) : CallWindowProcA(was, w, msg, wp, lp);
}

static BOOL CALLBACK FindGameWindow(HWND w, LPARAM out)
{
	DWORD pid = 0;
	RECT r = {};
	GetWindowThreadProcessId(w, &pid);
	if (pid != GetCurrentProcessId() || !IsWindowVisible(w) || GetWindow(w, GW_OWNER) || !GetClientRect(w, &r) || r.right < 300 || r.bottom < 200)
		return TRUE;
	char c[64] = {};
	GetClassNameA(w, c, 63);
	if (!strcmp(c, "ConsoleWindowClass"))
		return TRUE;
	*(HWND *)out = w;
	return FALSE;
}

// Call once per frame. 0 = nothing was dropped; 1 = only things that can't be used; 2 = a mod was added. The text stays for QoLDropText.
extern "C" __declspec(dllexport) int QoLDropped()
{
	if (!s_window || !IsWindow(s_window))			// the first time, or the game made itself a new window
	{
		static DWORD next;
		if (GetTickCount() < next)
			return 0;
		next = GetTickCount() + 1000;
		HWND w = NULL;
		EnumWindows(FindGameWindow, (LPARAM)&w);
		if (w && GetWindowThreadProcessId(w, NULL) == GetCurrentThreadId())
		{
			// The engine lets go of this DLL while the window is still open when the game closes: stay, or the window calls into nothing.
			HMODULE self;
			GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, (LPCSTR)&OnWindow, &self);
			s_window = w;
			s_windowProc = (WNDPROC)(IsWindowUnicode(w) ? SetWindowLongPtrW(w, GWLP_WNDPROC, (LONG_PTR)OnWindow) : SetWindowLongPtrA(w, GWLP_WNDPROC, (LONG_PTR)OnWindow));
			DragAcceptFiles(w, TRUE);
			OpenLog();
			Log("mods can be dropped on the game's window");
		}
	}
	int k = s_dropKind;
	s_dropKind = 0;
	return k;
}

// Letters 4*Part to 4*Part+3 of what was dropped, 0 at the end. Part -1: the player has been told, forget it.
extern "C" __declspec(dllexport) int QoLDropText(int Part)
{
	if (Part < 0)
	{
		s_dropText.clear();
		return 0;
	}
	unsigned r = 0;
	for (int k = 3; k >= 0; k--)
	{
		size_t i = 4 * (size_t)Part + k;
		r = r << 8 | (i < s_dropText.size() ? (u8)s_dropText[i] : 0);
	}
	return (int)r;
}

// Opens the Mods folder in Explorer. 1 = done.
extern "C" __declspec(dllexport) int QoLOpenMods()
{
	char full[1024] = {};
	CreateDirectoryA(ModsDir().c_str(), NULL);
	if (!GetFullPathNameA(ModsDir().c_str(), 1023, full, NULL) || !(GetFileAttributesA(full) & FILE_ATTRIBUTE_DIRECTORY) || !modzip::Exists(full))
		return 0;
	return (INT_PTR)ShellExecuteA(NULL, "explore", full, NULL, NULL, SW_SHOWNORMAL) > 32;
}

// What: 0 = how many functions it changes, 1 = do all players need it.
extern "C" __declspec(dllexport) int QoLModNumber(int Mod, int What)
{
	if (Mod < 0 || Mod >= (int)s_mods.size())
		return 0;
	return What ? s_mods[Mod].Everyone : (int)s_mods[Mod].Replace.size();
}

// Letters 4*Part to 4*Part+3 of a mod's text, 0 at the end. Field: 0 Id, 1 Name, 2 Version, 3 Author, 4 About, 5 Main, 6 Problem,
// 100 + 2n / 101 + 2n = the nth Replace line's left / right side.
extern "C" __declspec(dllexport) int QoLModText(int Mod, int Field, int Part)
{
	if (Mod < 0 || Mod >= (int)s_mods.size() || Part < 0)
		return 0;
	const auto &m = s_mods[Mod];
	const std::string *f[] = { &m.Id, &m.Name, &m.Version, &m.Author, &m.About, &m.Main, &m.Problem }, *s = NULL;
	if (Field >= 0 && Field < 7)
		s = f[Field];
	else if (Field >= 100 && (Field - 100) / 2 < (int)m.Replace.size())
		s = Field & 1 ? &m.Replace[(Field - 100) / 2].second : &m.Replace[(Field - 100) / 2].first;
	unsigned r = 0;
	for (int k = 3; s && k >= 0; k--)
	{
		size_t i = 4 * (size_t)Part + k;
		r = r << 8 | (i < s->size() ? (u8)(*s)[i] : 0);
	}
	return (int)r;
}

// Safe start. A small file exists from just before the mods load until the game has run for a while. Finding it at the
// next start, with the game that wrote it gone, means that start crashed.
// A normal quit removes it too (DllMain below): quitting soon after starting isn't a crash.
// What: 0 = did the last start crash (asking clears it), 1 = loading now, 2 = running fine.
static char s_marker[1024];				// our marker file, while it exists
static volatile LONG s_fatal;			// the first error that can have ended the game

// Sees every exception before anyone handles it. Those that are part of normal running don't count; anything else might be
// the crash, and then the marker stays, whichever way the engine ends the game afterwards.
static LONG CALLBACK OnException(EXCEPTION_POINTERS *e)
{
	DWORD c = e->ExceptionRecord->ExceptionCode;
	if (!s_probing && c != 0xE06D7363 /* C++ */ && c != 0xE0434352 /* .NET */ && c != 0x406D1388 /* thread name */
		&& c != 0x40010006 && c != 0x4001000A /* debug text */)
		InterlockedCompareExchange(&s_fatal, (LONG)c, 0);
	return EXCEPTION_CONTINUE_SEARCH;
}

BOOL WINAPI DllMain(HINSTANCE, DWORD why, LPVOID)
{
	static void *handler;
	if (why == DLL_PROCESS_ATTACH)
		handler = AddVectoredExceptionHandler(1, OnException);
	else if (why == DLL_PROCESS_DETACH)
	{
		if (handler)
			RemoveVectoredExceptionHandler(handler);
		if (s_marker[0] && !s_fatal)
			DeleteFileA(s_marker);
	}
	return TRUE;
}

extern "C" __declspec(dllexport) int QoLModSafe(int What)
{
	std::string p = ModsDir() + "\\loading-mods.txt";
	if (What == 1)
	{
		if (FILE *f = fopen(p.c_str(), "w"))
		{
			fprintf(f, "%lu\nThe game is loading mods. If this file is still here at the next start, the game crashed, and that start leaves the mods off.\n", GetCurrentProcessId());
			fclose(f);
			if (p.size() < sizeof s_marker)
				strcpy(s_marker, p.c_str());
			s_fatal = 0;				// errors before now were nothing to do with mods
		}
		return 1;
	}
	FILE *f = fopen(p.c_str(), "r");
	if (!f)
		return 0;
	unsigned long pid = 0;
	int got = fscanf(f, "%lu", &pid);
	fclose(f);
	if (What == 2)
	{
		if (got == 1 && pid == GetCurrentProcessId())
			DeleteFileA(p.c_str());
		s_marker[0] = 0;
		return 1;
	}
	if (HANDLE h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid))
	{
		char b[MAX_PATH] = {};
		DWORD n = MAX_PATH, code = 0;
		bool alive = GetExitCodeProcess(h, &code) && code == STILL_ACTIVE && QueryFullProcessImageNameA(h, 0, b, &n) && strstr(b, "UDK");
		CloseHandle(h);
		if (alive && pid != GetCurrentProcessId())
			return 0;				// a second game on this PC, still loading
	}
	DeleteFileA(p.c_str());
	Log("the last start crashed while loading mods: leaving them off this time");
	return 1;
}

// Writes text slot 2 to loader.log.
extern "C" __declspec(dllexport) int QoLModLog()
{
	OpenLog();
	Log("%s", s_text[2].c_str());
	return 1;
}

// After all mods: functions a mod's class overrides without a Replace line never run, which is easy to forget.
extern "C" __declspec(dllexport) int QoLModLint()
{
	int n = 0;
	std::vector<u8 *> seen;
	for (Route &r : s_routes)
	{
		u8 *c = ClassOf(r.With);
		if (!c || std::find(seen.begin(), seen.end(), c) != seen.end())
			continue;
		seen.push_back(c);
		for (u8 *k = At<u8 *>(c + F_Children); IsObj(k); k = At<u8 *>(k + F_Next))
			if (NameOf(At<u8 *>(k + O_Class)) == "Function" && Inherits(c, k)
				&& std::find_if(s_routes.begin(), s_routes.end(), [k](const Route &q) { return q.With == k; }) == s_routes.end())
			{
				Log("NOTE: %s has no Replace line in mod.txt, so the game doesn't use it", PathOf(k).c_str());
				n++;
			}
	}
	return n;
}
