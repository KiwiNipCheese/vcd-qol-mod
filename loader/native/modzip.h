// Mods dropped into the Mods folder as a .zip: unpacked into a folder of their own. Self-contained: reads ordinary zip files (stored
// or deflated entries), checks everything before anything in the Mods folder changes, and never writes outside it.
#pragma once
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <string>
#include <vector>
#include <algorithm>

namespace modzip
{
typedef std::vector<uint8_t> Bytes;
struct Entry { std::string Name; uint32_t Crc, Packed, Size, At; int Method; };

const uint32_t MAX_TOTAL = 1u << 30;		// 1 GB unpacked: more than any mod needs, less than a disk full of zeros
const size_t MAX_ENTRIES = 5000;

inline uint32_t U16(const uint8_t *p) { return p[0] | p[1] << 8; }
inline uint32_t U32(const uint8_t *p) { return U16(p) | U16(p + 2) << 16; }

// ---- deflate (RFC 1951)
struct Bits
{
	const uint8_t *In; size_t Len, Pos = 0; uint32_t Buf = 0; int Have = 0; bool Bad = false;
	int Get(int n)
	{
		while (Have < n)
		{
			if (Pos >= Len) { Bad = true; return 0; }
			Buf |= (uint32_t)In[Pos++] << Have;
			Have += 8;
		}
		int v = (int)(Buf & ((1u << n) - 1));
		Buf >>= n;
		Have -= n;
		return v;
	}
};

struct Huff
{
	short Count[16], Sym[288];
	// false if the code lengths don't make a usable code
	bool Make(const uint8_t *len, int n)
	{
		memset(Count, 0, sizeof Count);
		for (int i = 0; i < n; i++)
			Count[len[i]]++;
		int left = 1;
		for (int l = 1; l < 16; l++)
			if ((left = (left << 1) - Count[l]) < 0)
				return false;
		short off[16];
		off[1] = 0;
		for (int l = 1; l < 15; l++)
			off[l + 1] = off[l] + Count[l];
		for (int i = 0; i < n; i++)
			if (len[i])
				Sym[off[len[i]]++] = (short)i;
		return true;
	}
	int Read(Bits &b) const
	{
		int code = 0, first = 0, index = 0;
		for (int l = 1; l < 16; l++)
		{
			code |= b.Get(1);
			if (b.Bad)
				return -1;
			int c = Count[l];
			if (code - c < first)
				return Sym[index + (code - first)];
			index += c;
			first = (first + c) << 1;
			code <<= 1;
		}
		return -1;
	}
};

// Exactly size bytes, or false.
inline bool Inflate(const uint8_t *in, size_t len, Bytes &out, uint32_t size)
{
	static const short LB[29] = { 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258 };
	static const short LE[29] = { 0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0 };
	static const short DB[30] = { 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577 };
	static const short DE[30] = { 0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13 };
	Bits b = { in, len };
	out.clear();
	out.reserve(size);
	for (int last = 0; !last; )
	{
		last = b.Get(1);
		int type = b.Get(2);
		if (b.Bad || type == 3)
			return false;
		if (type == 0)
		{
			b.Buf = 0;
			b.Have = 0;
			if (b.Pos + 4 > b.Len)
				return false;
			uint32_t n = U16(in + b.Pos), inv = U16(in + b.Pos + 2);
			b.Pos += 4;
			if (n != (~inv & 0xffff) || b.Pos + n > b.Len || out.size() + n > size)
				return false;
			out.insert(out.end(), in + b.Pos, in + b.Pos + n);
			b.Pos += n;
			continue;
		}
		uint8_t lens[320] = {};
		int nl = 288, nd = 30;
		if (type == 1)
		{
			for (int i = 0; i < 288; i++)
				lens[i] = i < 144 ? 8 : i < 256 ? 9 : i < 280 ? 7 : 8;
			memset(lens + 288, 5, 30);
		}
		else
		{
			static const uint8_t ORDER[19] = { 16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15 };
			nl = b.Get(5) + 257;
			nd = b.Get(5) + 1;
			int nc = b.Get(4) + 4;
			if (b.Bad || nl > 286 || nd > 30)
				return false;
			uint8_t cl[19] = {};
			for (int i = 0; i < nc; i++)
				cl[ORDER[i]] = (uint8_t)b.Get(3);
			Huff h;
			if (b.Bad || !h.Make(cl, 19))
				return false;
			for (int i = 0; i < nl + nd; )
			{
				int s = h.Read(b), prev = 0, rep;
				if (s < 0)
					return false;
				if (s < 16)
				{
					lens[i++] = (uint8_t)s;
					continue;
				}
				if (s == 16)
				{
					if (!i)
						return false;
					prev = lens[i - 1];
					rep = 3 + b.Get(2);
				}
				else
					rep = s == 17 ? 3 + b.Get(3) : 11 + b.Get(7);
				if (b.Bad || i + rep > nl + nd)
					return false;
				while (rep--)
					lens[i++] = (uint8_t)prev;
			}
		}
		Huff hl, hd;
		if (!hl.Make(lens, nl) || !hd.Make(lens + nl, nd))
			return false;
		for (;;)
		{
			int s = hl.Read(b);
			if (s < 0)
				return false;
			if (s == 256)
				break;
			if (s < 256)
			{
				if (out.size() >= size)
					return false;
				out.push_back((uint8_t)s);
				continue;
			}
			if ((s -= 257) > 28)
				return false;
			int n = LB[s] + b.Get(LE[s]);
			int d = hd.Read(b);
			if (d < 0 || d > 29)
				return false;
			size_t dist = (size_t)DB[d] + b.Get(DE[d]);
			if (b.Bad || dist > out.size() || out.size() + n > size)
				return false;
			for (size_t from = out.size() - dist; n--; from++)
			{
				uint8_t c = out[from];
				out.push_back(c);
			}
		}
	}
	return out.size() == size;
}

inline uint32_t Crc32(const Bytes &d)
{
	static uint32_t t[256];
	if (!t[1])
		for (uint32_t i = 0; i < 256; i++)
		{
			uint32_t c = i;
			for (int k = 0; k < 8; k++)
				c = c & 1 ? 0xEDB88320 ^ c >> 1 : c >> 1;
			t[i] = c;
		}
	uint32_t c = 0xffffffff;
	for (uint8_t x : d)
		c = t[(c ^ x) & 255] ^ c >> 8;
	return ~c;
}

// ---- files
inline bool Load(const std::string &path, Bytes &d)
{
	HANDLE h = CreateFileA(path.c_str(), GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
	if (h == INVALID_HANDLE_VALUE)
		return false;
	LARGE_INTEGER n;
	bool ok = GetFileSizeEx(h, &n) && n.QuadPart < (LONGLONG)MAX_TOTAL;
	if (ok)
	{
		d.resize((size_t)n.QuadPart);
		DWORD got = 0;
		ok = d.empty() || (ReadFile(h, d.data(), (DWORD)d.size(), &got, NULL) && got == d.size());
	}
	CloseHandle(h);
	return ok;
}

inline bool Save(const std::string &path, const Bytes &d)
{
	HANDLE h = CreateFileA(path.c_str(), GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
	if (h == INVALID_HANDLE_VALUE)
		return false;
	DWORD put = 0;
	bool ok = d.empty() || (WriteFile(h, d.data(), (DWORD)d.size(), &put, NULL) && put == d.size());
	return CloseHandle(h) && ok;
}

inline bool Exists(const std::string &p) { return GetFileAttributesA(p.c_str()) != INVALID_FILE_ATTRIBUTES; }

// Links are removed, never followed.
inline bool RemoveTree(const std::string &dir)
{
	DWORD a = GetFileAttributesA(dir.c_str());
	if (a == INVALID_FILE_ATTRIBUTES)
		return true;
	if (!(a & FILE_ATTRIBUTE_REPARSE_POINT))
	{
		WIN32_FIND_DATAA d;
		HANDLE h = FindFirstFileA((dir + "\\*").c_str(), &d);
		if (h != INVALID_HANDLE_VALUE)
		{
			do
			{
				std::string p = dir + "\\" + d.cFileName;
				if (!strcmp(d.cFileName, ".") || !strcmp(d.cFileName, ".."))
					continue;
				if (d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
					RemoveTree(p);
				else
				{
					SetFileAttributesA(p.c_str(), FILE_ATTRIBUTE_NORMAL);
					DeleteFileA(p.c_str());
				}
			} while (FindNextFileA(h, &d));
			FindClose(h);
		}
	}
	return RemoveDirectoryA(dir.c_str()) != 0;
}

// One part of a path that is safe to make: plain characters, no "..", no drive, no device names.
inline bool SafePart(const std::string &s)
{
	if (s.empty() || s.size() > 100 || s == "." || s == ".." || s.back() == '.' || s.back() == ' ')
		return false;
	for (char ch : s)
		if ((uint8_t)ch < 32 || (uint8_t)ch > 126 || strchr("<>:\"|?*\\/", ch))
			return false;
	std::string b = s.substr(0, s.find('.'));
	static const char *dev[] = { "CON", "PRN", "AUX", "NUL" };
	for (const char *x : dev)
		if (!_stricmp(b.c_str(), x))
			return false;
	return !(b.size() == 4 && (!_strnicmp(b.c_str(), "COM", 3) || !_strnicmp(b.c_str(), "LPT", 3)) && b[3] >= '0' && b[3] <= '9');
}

inline std::vector<std::string> Parts(const std::string &name)
{
	std::vector<std::string> v;
	for (size_t a = 0; a <= name.size(); )
	{
		size_t b = name.find('/', a);
		if (b == std::string::npos)
			b = name.size();
		v.push_back(name.substr(a, b - a));
		a = b + 1;
	}
	return v;
}

// The files in a zip (folders left out), names with forward slashes. Why it can't be read, or "".
inline std::string List(const Bytes &z, std::vector<Entry> &out)
{
	const char *bad = "The zip is damaged or not finished downloading.";
	if (z.size() < 22)
		return bad;
	size_t e = z.size() - 22, stop = z.size() > 65557 ? z.size() - 65557 : 0;
	while (U32(&z[e]) != 0x06054b50)
	{
		if (e == stop)
			return bad;
		e--;
	}
	uint32_t n = U16(&z[e + 10]), at = U32(&z[e + 16]);
	if (n == 0xffff || at == 0xffffffff || n > MAX_ENTRIES)
		return "The zip is too big.";
	uint64_t total = 0;
	size_t o = at;
	for (uint32_t i = 0; i < n; i++)
	{
		if (o + 46 > z.size() || U32(&z[o]) != 0x02014b50)
			return bad;
		uint32_t flags = U16(&z[o + 8]), nl = U16(&z[o + 28]), skip = nl + U16(&z[o + 30]) + U16(&z[o + 32]);
		if (o + 46 + skip > z.size())
			return bad;
		Entry x;
		x.Method = U16(&z[o + 10]);
		x.Crc = U32(&z[o + 16]);
		x.Packed = U32(&z[o + 20]);
		x.Size = U32(&z[o + 24]);
		x.Name.assign((const char *)&z[o + 46], nl);
		std::replace(x.Name.begin(), x.Name.end(), '\\', '/');		// some Windows programs write these
		uint32_t local = U32(&z[o + 42]);
		o += 46 + skip;
		if (x.Name.empty() || x.Name.back() == '/')
			continue;
		if (flags & 1)
			return "The zip has a password.";
		if (x.Method != 0 && x.Method != 8)
			return "The zip was made in a way the loader can't read: unzip it yourself.";
		if ((uint64_t)local + 30 > z.size() || U32(&z[local]) != 0x04034b50)
			return bad;
		x.At = local + 30 + U16(&z[local + 26]) + U16(&z[local + 28]);
		if ((uint64_t)x.At + x.Packed > z.size() || (x.Method == 0 && x.Packed != x.Size))
			return bad;
		if ((total += x.Size) > MAX_TOTAL)
			return "The zip is too big.";
		out.push_back(x);
	}
	return "";
}

inline bool Read(const Bytes &z, const Entry &x, Bytes &d)
{
	if (x.Method == 0)
		d.assign(z.begin() + x.At, z.begin() + x.At + x.Packed);
	else if (!Inflate(&z[0] + x.At, x.Packed, d, x.Size))
		return false;
	return Crc32(d) == x.Crc;
}

// The name of the mod's script package, from its mod.txt: that is what its folder is called, whatever the zip is called.
inline std::string PackageOf(const Bytes &txt)
{
	std::string t(txt.begin(), txt.end()), found;
	for (const std::string &raw : [&] { std::string u = t; std::replace(u.begin(), u.end(), '\r', '\n'); std::replace(u.begin(), u.end(), '/', '|');
		std::replace(u.begin(), u.end(), '\n', '/'); return Parts(u); }())
	{
		std::string l;
		for (char c : raw)
			if (c != ' ' && c != '\t')
				l += c;
		size_t v = !_strnicmp(l.c_str(), "Main=", 5) ? 5 : std::string::npos;
		if (!_strnicmp(l.c_str(), "Replace=", 8) && found.empty() && l.find("->") != std::string::npos)
			v = l.find("->") + 2;
		if (v == std::string::npos)
			continue;
		found = l.substr(v, l.find('.', v) - v);
		if (v == 5)
			break;
	}
	return found;
}

struct Result { std::vector<std::string> Mods; std::string Problem; };

// The folder names the mods in a zip will get, or why it isn't one. Reads only.
inline Result Peek(const std::string &path)
{
	Result r;
	Bytes z;
	std::vector<Entry> list;
	if (!Load(path, z))
		r.Problem = "The zip can't be opened: is another program using it?";
	else if ((r.Problem = List(z, list)).empty())
	{
		for (const Entry &x : list)
		{
			size_t s = x.Name.rfind('/');
			if (_stricmp(x.Name.c_str() + (s == std::string::npos ? 0 : s + 1), "mod.txt"))
				continue;
			Bytes d;
			std::string id = Read(z, x, d) ? PackageOf(d) : "";
			if (id.empty() && s != std::string::npos)
				id = Parts(x.Name.substr(0, s)).back();
			r.Mods.push_back(id);			// "" = it will be called after the zip
		}
		if (r.Mods.empty())
			r.Problem = "There is no mod.txt in it, so it isn't a mod for this loader.";
	}
	return r;
}

// Unpacks the mods in Mods\file. The zip itself ends up in Mods\Unpacked zips, or stays where it is if there's a problem.
inline Result Unpack(const std::string &mods, const std::string &file)
{
	Result r;
	Bytes z;
	std::vector<Entry> list;
	if (!Load(mods + "\\" + file, z))
	{
		r.Problem = "The zip can't be opened: is another program using it?";
		return r;
	}
	if (!(r.Problem = List(z, list)).empty())
		return r;

	// every folder in it with a mod.txt, except inside another mod
	std::vector<std::string> roots;
	for (const Entry &x : list)
	{
		size_t s = x.Name.rfind('/');
		if (!_stricmp(x.Name.c_str() + (s == std::string::npos ? 0 : s + 1), "mod.txt"))
			roots.push_back(s == std::string::npos ? "" : x.Name.substr(0, s + 1));
	}
	std::sort(roots.begin(), roots.end());
	std::vector<std::string> top;
	for (const std::string &a : roots)
		if (std::find_if(top.begin(), top.end(), [&](const std::string &b) { return a.compare(0, b.size(), b) == 0; }) == top.end())
			top.push_back(a);
	if (top.empty())
	{
		r.Problem = "There is no mod.txt in it, so it isn't a mod for this loader.";
		return r;
	}

	size_t cut = mods.rfind('\\');
	std::string work = mods.substr(0, cut == std::string::npos ? 0 : cut) + "\\QoL unpacking";		// not in Mods: the game searches that
	RemoveTree(work);
	if (!CreateDirectoryA(work.c_str(), NULL))
	{
		r.Problem = "Can't write to the game's folder.";
		return r;
	}
	std::vector<std::string> ids;
	for (const std::string &root : top)
	{
		std::string id;
		for (const Entry &x : list)
			if (!_stricmp(x.Name.c_str(), (root + "mod.txt").c_str()))
			{
				Bytes d;
				if (Read(z, x, d))
					id = PackageOf(d);
			}
		if (id.empty() && !root.empty())
		{
			std::vector<std::string> p = Parts(root.substr(0, root.size() - 1));
			id = p.back();
		}
		if (id.empty())
			id = file.substr(0, file.rfind('.'));
		if (!SafePart(id) || !_stricmp(id.c_str(), "Unpacked zips"))
			r.Problem = "The mod has a name the loader can't use as a folder.";
		if (std::find_if(ids.begin(), ids.end(), [&](const std::string &q) { return !_stricmp(q.c_str(), id.c_str()); }) != ids.end())
			r.Problem = "There are two mods with the same name in it.";
		std::string base = work + "\\" + id;
		if (r.Problem.empty() && !CreateDirectoryA(base.c_str(), NULL))
			r.Problem = "Can't write to the game's folder.";
		for (const Entry &x : list)
		{
			if (!r.Problem.empty())
				break;
			if (x.Name.compare(0, root.size(), root) != 0)
				continue;
			std::vector<std::string> p = Parts(x.Name.substr(root.size()));
			std::string path = base;
			for (size_t i = 0; i < p.size() && r.Problem.empty(); i++)
			{
				if (!SafePart(p[i]) || path.size() + p[i].size() > 240)
				{
					r.Problem = "A file in it has a name that isn't allowed: " + x.Name.substr(0, 60);
					for (char &c : r.Problem)
						if ((uint8_t)c < 32 || (uint8_t)c > 126)
							c = '?';
				}
				path += "\\" + p[i];
				if (r.Problem.empty() && i + 1 < p.size() && !Exists(path) && !CreateDirectoryA(path.c_str(), NULL))
					r.Problem = "Can't write to the game's folder.";
			}
			Bytes d;
			if (r.Problem.empty() && !Read(z, x, d))
				r.Problem = "The zip is damaged or not finished downloading.";
			if (r.Problem.empty() && !Save(path, d))
				r.Problem = "Can't write to the game's folder. Is the disk full?";
		}
		ids.push_back(id);
	}

	// Everything is unpacked and checked. The zip goes away first: whatever happens next, it can't be unpacked again at every start.
	std::string done = mods + "\\Unpacked zips";
	if (r.Problem.empty())
	{
		CreateDirectoryA(done.c_str(), NULL);
		if (!MoveFileExA((mods + "\\" + file).c_str(), (done + "\\" + file).c_str(), MOVEFILE_REPLACE_EXISTING))
			r.Problem = "The zip can't be moved: is another program using it?";
	}
	if (r.Problem.empty())
		for (const std::string &id : ids)
		{
			std::string to = mods + "\\" + id, old = work + "\\old " + id;
			// an earlier version of the same mod makes room, and comes back if the new one can't take its place
			bool had = Exists(to);
			if (had && !Exists(to + "\\mod.txt"))
				r.Problem = "There is already a folder called " + id + " that isn't a mod.";
			else if (had && !MoveFileA(to.c_str(), old.c_str()))
				r.Problem = "The earlier version of " + id + " is in use.";
			else if (!MoveFileA((work + "\\" + id).c_str(), to.c_str()))
			{
				if (had)
					MoveFileA(old.c_str(), to.c_str());
				r.Problem = "Can't write to the Mods folder.";
			}
			else
				r.Mods.push_back(id);
			if (!r.Problem.empty())
			{
				MoveFileExA((done + "\\" + file).c_str(), (mods + "\\" + file).c_str(), 0);
				break;
			}
		}
	RemoveTree(work);
	return r;
}
}
