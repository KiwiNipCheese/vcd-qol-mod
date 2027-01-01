// =====================================================================================================================
// QoLSteamNet: a stand-in steam_api64.dll for Viscera Cleanup Detail (UDK, 2013 Steamworks, SteamNetworking005).
//
// The game's networking runs on Steam's first-generation peer-to-peer API (ISteamNetworking), with relay fallback
// turned off by the engine. This library sits in front of the original steam_api64.dll (renamed steam_api64_o.dll):
// every export is forwarded to it, except that SteamNetworking() / SteamGameServerNetworking() hand the engine an
// object with the same layout that sends and receives through ISteamNetworkingMessages002, Steam's modern drop-in
// for the same model (relayed through Valve's network, with proper NAT traversal). The two old connection callbacks
// the engine registers (P2PSessionRequest_t 1202, P2PSessionConnectFail_t 1203) are fed from the modern ones
// (1251, 1252).
//
// The engine uses six calls: SendP2PPacket, IsP2PPacketAvailable, ReadP2PPacket,
// AcceptP2PSessionWithUser, CloseP2PSessionWithUser, AllowP2PPacketRelay. Everything else is forwarded to the original
// interface. If the modern interface can't be had, or QoLSteamNet.off exists next to this DLL, every call goes to the
// original: the game behaves exactly as without this library.
//
// 1.1: starts Steam's relay network as soon as networking is first asked for (InitRelayNetworkAccess), instead of on
// the first connection, which otherwise waits while Steam fetches the relay setup and measures relay pings. Logs when
// the relay network is ready, and the first packet each way per player per channel.
// 1.1.1: 1.1 called the wrong interface slot for that and crashed the game at startup; fixed and every call guarded.
// 1.3.0: three networking modes, chosen by QoLSteamNet.mode next to this DLL (read at startup; the QoL tab in Options
// writes it): "modern" (default), "relay" (the original networking, but the engine's AllowP2PPacketRelay(false) is
// answered with true: what the UDK.exe relay patch does, without patching the exe) and "old" (everything passed
// straight to the original library). QoLSteamNet.off still means "old". QoLNet_Mode tells the stats helper which.
// 1.4.1: unzips mods in the Mods folder before the game starts (earlyzip.h).
// 1.2.1: the connecting panel's attempt starts over when the player rejoins the same host (it showed "connected"
// from the last visit): reset when that session closes, or when sending to it again after 10 s of silence.
//
// Log: QoLSteamNet.log next to this DLL (startup, interfaces, sessions; not every packet).
// =====================================================================================================================
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stddef.h>
#include <stdarg.h>
#include "forwards.h"
#include "earlyzip.h"

typedef int32_t HSteamPipe;
typedef int32_t HSteamUser;
typedef uint64_t uint64;
typedef uint32_t uint32;
typedef uint16_t uint16;
typedef uint8_t uint8;

// ---------------------------------------------------------------------------------------------------------------------
// Steam types (hand-written; layouts checked against the shipped steam_api64.dll and the Steamworks SDK)
// ---------------------------------------------------------------------------------------------------------------------
#pragma pack(push, 8)
struct P2PSessionRequest_t { uint64 m_steamIDRemote; };                                 // 1202
struct P2PSessionConnectFail_t { uint64 m_steamIDRemote; uint8 m_eP2PSessionError; };  // 1203

enum { k_ESteamNetworkingIdentityType_SteamID = 16 };
struct SteamNetworkingIdentity
{
	int32_t m_eType;
	int32_t m_cbSize;
	union { uint64 m_steamID64; uint8 m_raw[128]; };
};
struct SteamNetworkingMessage_t
{
	void *m_pData;
	int m_cbSize;
	uint32 m_conn;
	SteamNetworkingIdentity m_identityPeer;
	int64_t m_nConnUserData;
	int64_t m_usecTimeReceived;
	int64_t m_nMessageNumber;
	void (*m_pfnFreeData)(SteamNetworkingMessage_t *);
	void (*m_pfnRelease)(SteamNetworkingMessage_t *);
	int m_nChannel;
	int m_nFlags;
	int64_t m_nUserData;
	uint16 m_idxLane;
	uint16 _pad1__;
};
struct SteamNetworkingMessagesSessionRequest_t { SteamNetworkingIdentity m_identityRemote; };   // 1251
struct SteamNetworkingMessagesSessionFailed_t { SteamNetworkingIdentity m_identityRemote; };    // 1252 (start of m_info)
#pragma pack(pop)
static_assert(sizeof(SteamNetworkingIdentity) == 136, "SteamNetworkingIdentity");
static_assert(offsetof(SteamNetworkingMessage_t, m_identityPeer) == 16, "identity offset");
static_assert(offsetof(SteamNetworkingMessage_t, m_pfnRelease) == 184, "release offset");
static_assert(sizeof(P2PSessionConnectFail_t) == 16, "P2PSessionConnectFail_t");

enum { k_EResultOK = 1 };
enum // ISteamNetworkingMessages send flags
{
	k_nSteamNetworkingSend_NoNagle = 1,
	k_nSteamNetworkingSend_Reliable = 8,
	k_nSteamNetworkingSend_AutoRestartBrokenSession = 32,
};
enum { k_EP2PSessionErrorTimeout = 4 };
// GetSessionConnectionInfo: ESteamNetworkingConnectionState, SteamNetConnectionInfo_t (696 bytes; m_nFlags at 440,
// after the identity, user data, listen socket, address, POP ids, state, end reason and two 128-char strings) and
// SteamNetConnectionRealTimeStatus_t (m_eState, m_nPing, m_flConnectionQualityLocal, ...). Buffers are oversized.
enum
{
	k_EConnectionState_Connected = 3,
	k_EConnectionState_ClosedByPeer = 4,
	k_EConnectionState_ProblemDetectedLocally = 5,
	k_nConnectionInfoFlags_Relayed = 16,
	k_cbConnectionInfo = 1024,
	k_offInfoFlags = 440,
	k_cbRealTimeStatus = 256,
};

// The old ISteamNetworking (SteamNetworking005), in vtable order. No overloads, so the compiler keeps this order.
class ISteamNetworking005
{
public:
	virtual bool SendP2PPacket(uint64 steamIDRemote, const void *pubData, uint32 cubData, int eP2PSendType, int nChannel) = 0;
	virtual bool IsP2PPacketAvailable(uint32 *pcubMsgSize, int nChannel) = 0;
	virtual bool ReadP2PPacket(void *pubDest, uint32 cubDest, uint32 *pcubMsgSize, uint64 *psteamIDRemote, int nChannel) = 0;
	virtual bool AcceptP2PSessionWithUser(uint64 steamIDRemote) = 0;
	virtual bool CloseP2PSessionWithUser(uint64 steamIDRemote) = 0;
	virtual bool CloseP2PChannelWithUser(uint64 steamIDRemote, int nChannel) = 0;
	virtual bool GetP2PSessionState(uint64 steamIDRemote, void *pConnectionState) = 0;
	virtual bool AllowP2PPacketRelay(bool bAllow) = 0;
	virtual uint32 CreateListenSocket(int nVirtualP2PPort, uint32 nIP, uint16 nPort, bool bAllowUseOfPacketRelay) = 0;
	virtual uint32 CreateP2PConnectionSocket(uint64 steamIDTarget, int nVirtualPort, int nTimeoutSec, bool bAllowUseOfPacketRelay) = 0;
	virtual uint32 CreateConnectionSocket(uint32 nIP, uint16 nPort, int nTimeoutSec) = 0;
	virtual bool DestroySocket(uint32 hSocket, bool bNotifyRemoteEnd) = 0;
	virtual bool DestroyListenSocket(uint32 hSocket, bool bNotifyRemoteEnd) = 0;
	virtual bool SendDataOnSocket(uint32 hSocket, void *pubData, uint32 cubData, bool bReliable) = 0;
	virtual bool IsDataAvailableOnSocket(uint32 hSocket, uint32 *pcubMsgSize) = 0;
	virtual bool RetrieveDataFromSocket(uint32 hSocket, void *pubDest, uint32 cubDest, uint32 *pcubMsgSize) = 0;
	virtual bool IsDataAvailable(uint32 hListenSocket, uint32 *pcubMsgSize, uint32 *phSocket) = 0;
	virtual bool RetrieveData(uint32 hListenSocket, void *pubDest, uint32 cubDest, uint32 *pcubMsgSize, uint32 *phSocket) = 0;
	virtual bool GetSocketInfo(uint32 hSocket, uint64 *pSteamIDRemote, int *peSocketStatus, uint32 *punIPRemote, uint16 *punPortRemote) = 0;
	virtual bool GetListenSocketInfo(uint32 hListenSocket, uint32 *pnIP, uint16 *pnPort) = 0;
	virtual int GetSocketConnectionType(uint32 hSocket) = 0;
	virtual int GetMaxPacketSize(uint32 hSocket) = 0;
};

// ISteamNetworkingMessages002, in vtable order.
class ISteamNetworkingMessages002
{
public:
	virtual int SendMessageToUser(const SteamNetworkingIdentity &identityRemote, const void *pubData, uint32 cubData, int nSendFlags, int nRemoteChannel) = 0;
	virtual int ReceiveMessagesOnChannel(int nLocalChannel, SteamNetworkingMessage_t **ppOutMessages, int nMaxMessages) = 0;
	virtual bool AcceptSessionWithUser(const SteamNetworkingIdentity &identityRemote) = 0;
	virtual bool CloseSessionWithUser(const SteamNetworkingIdentity &identityRemote) = 0;
	virtual bool CloseChannelWithUser(const SteamNetworkingIdentity &identityRemote, int nLocalChannel) = 0;
	virtual int GetSessionConnectionInfo(const SteamNetworkingIdentity &identityRemote, void *pConnectionInfo, void *pQuickStatus) = 0;
};

// ISteamNetworkingUtils004, slots 0-7 (nothing past them is called). InitRelayNetworkAccess() is NOT a slot: in the
// SDK it's an inline helper that calls CheckPingDataUpToDate(1e10f). (1.1 assumed it was slot 1, which is
// GetRelayNetworkStatus, and crashed.) Checked against real Steam.
class ISteamNetworkingUtils004
{
public:
	virtual void *AllocateMessage(int cbAllocateBuffer) = 0;                      // 0
	virtual int GetRelayNetworkStatus(void *pDetailsOrNull) = 0;                  // 1: ESteamNetworkingAvailability
	virtual float GetLocalPingLocation(void *result) = 0;                         // 2
	virtual int EstimatePingTimeBetweenTwoLocations(const void *, const void *) = 0; // 3
	virtual int EstimatePingTimeFromLocalHost(const void *) = 0;                  // 4
	virtual void ConvertPingLocationToString(const void *, char *, int) = 0;      // 5
	virtual bool ParsePingLocationString(const char *, void *) = 0;               // 6
	virtual bool CheckPingDataUpToDate(float flMaxAgeSeconds) = 0;                // 7
};

// Every utils call is guarded: if Steam's layout ever differs, the relay warm-up switches itself off instead of
// taking the game down. (No C++ objects in these, so SEH is allowed.)
static bool SafeStartRelay(ISteamNetworkingUtils004 *u)
{
	__try { u->CheckPingDataUpToDate(1e10f); return true; }
	__except (EXCEPTION_EXECUTE_HANDLER) { return false; }
}
static bool SafeRelayStatus(ISteamNetworkingUtils004 *u, int *status)
{
	__try { *status = u->GetRelayNetworkStatus(nullptr); return true; }
	__except (EXCEPTION_EXECUTE_HANDLER) { return false; }
}
enum { k_ESteamNetworkingAvailability_Current = 100 };

static const char *AvailabilityName(int a)
{
	switch (a)
	{
	case -102: return "can't try";
	case -101: return "failed";
	case -100: return "lost (was working)";
	case -10: return "retrying";
	case 1: return "not started";
	case 2: return "waiting";
	case 3: return "starting";
	case 100: return "ready";
	default: return "unknown";
	}
}

// The old callback object layout the shipped steam_api64.dll dispatches to (MSVC orders the two Run overloads in
// reverse): slot 0 Run(data, ioFailure, call), slot 1 Run(data), slot 2 GetCallbackSizeBytes; flags byte at +8
// (bit 1 = registered, bit 2 = game server), callback id at +12. Distinct names keep this order without overloads.
class CCallbackBase
{
public:
	virtual void RunCallResult(void *pvParam, bool bIOFailure, uint64 hSteamAPICall) = 0;
	virtual void Run(void *pvParam) = 0;
	virtual int GetCallbackSizeBytes() = 0;
	uint8 m_nCallbackFlags;
	int m_iCallback;
};
static_assert(offsetof(CCallbackBase, m_nCallbackFlags) == 8, "flags offset");
static_assert(offsetof(CCallbackBase, m_iCallback) == 12, "id offset");
enum { k_ECallbackFlagsGameServer = 2 };

// ---------------------------------------------------------------------------------------------------------------------
// Original steam_api64 (renamed), logging, settings
// ---------------------------------------------------------------------------------------------------------------------
static HMODULE g_self, g_orig;
static wchar_t g_dir[MAX_PATH];
static CRITICAL_SECTION g_lock;
static FILE *g_log;
static bool g_off;		// not modern networking (mode relay or old)
static int g_mode;		// 0 modern, 1 relay (original networking with Steam's relay allowed), 2 old (pure passthrough)

typedef void *(*PFN_Iface)();
typedef void (*PFN_RegCb)(CCallbackBase *, int);
typedef void (*PFN_UnregCb)(CCallbackBase *);
typedef HSteamUser (*PFN_User)();
typedef HSteamPipe (*PFN_Pipe)();
static PFN_Iface o_SteamNetworking, o_SteamGameServerNetworking, o_SteamClient;
static PFN_RegCb o_RegisterCallback;
static PFN_UnregCb o_UnregisterCallback;
static PFN_User o_GetHSteamUser, o_GS_GetHSteamUser;
static PFN_Pipe o_GetHSteamPipe, o_GS_GetHSteamPipe;
static void **o_g_pSteamClientGameServer;

static void Log(const char *fmt, ...)
{
	if (!g_log)
		return;
	char buf[1024];
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(buf, sizeof(buf), fmt, ap);
	va_end(ap);
	SYSTEMTIME t;
	GetLocalTime(&t);
	fprintf(g_log, "[%02d:%02d:%02d.%03d] %s\n", t.wHour, t.wMinute, t.wSecond, t.wMilliseconds, buf);
	fflush(g_log);
}

static bool Init()
{
	static bool done, ok;
	if (done)
		return ok;
	done = true;
	wchar_t path[MAX_PATH];
	swprintf(path, MAX_PATH, L"%ls\\QoLSteamNet.log", g_dir);
	g_log = _wfopen(path, L"w");
	// mode: QoLSteamNet.mode ("modern", "relay" or "old"); QoLSteamNet.off (older switch) = old
	g_mode = 0;
	swprintf(path, MAX_PATH, L"%ls\\QoLSteamNet.mode", g_dir);
	if (FILE *mf = _wfopen(path, L"r"))
	{
		char word[32] = {};
		if (fscanf(mf, "%31s", word) == 1)
		{
			if (_stricmp(word, "relay") == 0)
				g_mode = 1;
			else if (_stricmp(word, "old") == 0)
				g_mode = 2;
		}
		fclose(mf);
	}
	swprintf(path, MAX_PATH, L"%ls\\QoLSteamNet.off", g_dir);
	if (GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)
		g_mode = 2;
	g_off = g_mode != 0;
	swprintf(path, MAX_PATH, L"%ls\\steam_api64_o.dll", g_dir);
	g_orig = LoadLibraryW(path);
	if (!g_orig)
	{
		Log("FATAL: could not load steam_api64_o.dll (error %lu)", GetLastError());
		return false;
	}
#define GET(var, type, name) var = (type)GetProcAddress(g_orig, name)
	GET(o_SteamNetworking, PFN_Iface, "SteamNetworking");
	GET(o_SteamGameServerNetworking, PFN_Iface, "SteamGameServerNetworking");
	GET(o_SteamClient, PFN_Iface, "SteamClient");
	GET(o_RegisterCallback, PFN_RegCb, "SteamAPI_RegisterCallback");
	GET(o_UnregisterCallback, PFN_UnregCb, "SteamAPI_UnregisterCallback");
	GET(o_GetHSteamUser, PFN_User, "SteamAPI_GetHSteamUser");
	GET(o_GetHSteamPipe, PFN_Pipe, "SteamAPI_GetHSteamPipe");
	GET(o_GS_GetHSteamUser, PFN_User, "SteamGameServer_GetHSteamUser");
	GET(o_GS_GetHSteamPipe, PFN_Pipe, "SteamGameServer_GetHSteamPipe");
	GET(o_g_pSteamClientGameServer, void **, "g_pSteamClientGameServer");
#undef GET
	ok = o_SteamNetworking && o_SteamGameServerNetworking && o_SteamClient && o_RegisterCallback && o_UnregisterCallback
		&& o_GetHSteamUser && o_GetHSteamPipe && o_GS_GetHSteamUser && o_GS_GetHSteamPipe;
	Log("QoLSteamNet 1.4.1: %s; mode: %s", ok ? "original steam_api64 loaded" : "FATAL: missing exports in steam_api64_o.dll",
		g_mode == 0 ? "modern Steam networking" : g_mode == 1 ? "original networking with Steam's relay allowed"
		: "original networking, passed through unchanged");
	return ok;
}

// ISteamClient012: slot 12 is GetISteamGenericInterface(user, pipe, version).
static void *GetGenericInterface(void *client, HSteamUser user, HSteamPipe pipe, const char *version)
{
	typedef void *(*PFN)(void *self, HSteamUser, HSteamPipe, const char *);
	return ((PFN *)(*(void ***)client))[12](client, user, pipe, version);
}

static SteamNetworkingIdentity Ident(uint64 id)
{
	SteamNetworkingIdentity r;
	memset(&r, 0, sizeof(r));
	r.m_eType = k_ESteamNetworkingIdentityType_SteamID;
	r.m_cbSize = 8;
	r.m_steamID64 = id;
	return r;
}

static uint64 SteamIdOf(const SteamNetworkingIdentity &i)
{
	return i.m_eType == k_ESteamNetworkingIdentityType_SteamID ? i.m_steamID64 : 0;
}

// ---------------------------------------------------------------------------------------------------------------------
// The stand-in ISteamNetworking
// ---------------------------------------------------------------------------------------------------------------------
class QoLNetworking : public ISteamNetworking005
{
public:
	QoLNetworking(bool server, ISteamNetworking005 *real) : m_server(server), m_real(real) {}

	ISteamNetworkingMessages002 *Messages()
	{
		if (m_triedMessages)
			return m_msgs;
		m_triedMessages = true;
		if (g_off)
			return nullptr;
		void *client = nullptr;
		HSteamUser user;
		HSteamPipe pipe;
		if (m_server)
		{
			client = o_g_pSteamClientGameServer ? *o_g_pSteamClientGameServer : nullptr;
			if (!client)
				client = o_SteamClient();
			user = o_GS_GetHSteamUser();
			pipe = o_GS_GetHSteamPipe();
		}
		else
		{
			client = o_SteamClient();
			user = o_GetHSteamUser();
			pipe = o_GetHSteamPipe();
		}
		if (client && user && pipe)
			m_msgs = (ISteamNetworkingMessages002 *)GetGenericInterface(client, user, pipe, "SteamNetworkingMessages002");
		Log("%s: SteamNetworkingMessages002 %s (client %p, user %d, pipe %d)", Name(),
			m_msgs ? "acquired: using modern Steam networking" : "NOT available: using the original networking",
			client, user, pipe);
		if (m_msgs)
		{
			// Start the relay network now, so it's ready before anyone joins.
			m_utils = (ISteamNetworkingUtils004 *)GetGenericInterface(client, user, pipe, "SteamNetworkingUtils004");
			if (m_utils)
			{
				m_relayStart = GetTickCount64();
				if (!SafeRelayStatus(m_utils, &m_relayState) || !SafeStartRelay(m_utils))
				{
					m_utils = nullptr;
					Log("%s: SteamNetworkingUtils004 didn't behave as expected: relay warm-up off (networking unaffected)", Name());
				}
				else
				{
					Log("%s: relay network warm-up started (%s)", Name(), AvailabilityName(m_relayState));
					if (m_relayState == k_ESteamNetworkingAvailability_Current)
						m_relayReady = true;
				}
			}
			else
				Log("%s: SteamNetworkingUtils004 not available: relay network starts on the first connection", Name());
		}
		return m_msgs;
	}

	// Logs relay-network changes until it's ready (checked at most twice a second, from the engine's polling).
	void WatchRelay()
	{
		if (!m_utils || m_relayReady)
			return;
		ULONGLONG now = GetTickCount64();
		if (now - m_relayChecked < 500)
			return;
		m_relayChecked = now;
		int s = 0;
		if (!SafeRelayStatus(m_utils, &s))
		{
			m_utils = nullptr;
			Log("%s: relay status check failed: relay warm-up off (networking unaffected)", Name());
			return;
		}
		if (s == m_relayState)
			return;
		m_relayState = s;
		Log("%s: relay network %s after %.1f s", Name(), AvailabilityName(s), (now - m_relayStart) / 1000.0);
		if (s == k_ESteamNetworkingAvailability_Current)
			m_relayReady = true;
	}

	const char *Name() const { return m_server ? "host" : "player"; }

	bool SendP2PPacket(uint64 id, const void *data, uint32 cb, int type, int ch) override
	{
		ISteamNetworkingMessages002 *m = Messages();
		if (!m)
			return m_real->SendP2PPacket(id, data, cb, type, ch);
		// old EP2PSend: 0 unreliable, 1 unreliable no delay, 2 reliable, 3 reliable with buffering
		int flags = k_nSteamNetworkingSend_AutoRestartBrokenSession;
		if (type == 2 || type == 3)
			flags |= k_nSteamNetworkingSend_Reliable;
		if (type != 3)
			flags |= k_nSteamNetworkingSend_NoNagle;
		SteamNetworkingIdentity who = Ident(id);
		ULONGLONG now = GetTickCount64();
		if (!m_server && (id != m_connectTarget || now - m_connectLast > 10000))
		{
			// a new connection attempt (the engine only ever talks to one host): time it for the connecting screen
			m_connectTarget = id;
			m_connectStart = now;
			m_connectReplied = false;
		}
		if (!m_server && id == m_connectTarget)
			m_connectLast = now;   // silence is measured from the last packet either way
		int r = m->SendMessageToUser(who, data, cb, flags, ch);
		NotePeer(id, ch, true, r);
		return r == k_EResultOK;
	}

public:
	// Connection state with a peer for the stats exports. Returns 1 connected (ping/quality/route filled in),
	// 0 connecting or no session, 2 failed, -1 modern networking not in use.
	int PeerStats(uint64 id, int *ping, int *quality, int *route)
	{
		ISteamNetworkingMessages002 *m = Messages();
		if (!m)
			return -1;
		uint8 info[k_cbConnectionInfo] = {};
		uint8 status[k_cbRealTimeStatus] = {};
		int state = m->GetSessionConnectionInfo(Ident(id), info, status);
		int flags = *(int *)(info + k_offInfoFlags);
		if (ping) *ping = *(int *)(status + 4);
		if (quality) *quality = (int)(*(float *)(status + 8) * 100.0f + 0.5f);
		if (route) *route = (flags & k_nConnectionInfoFlags_Relayed) ? 2 : 1;
		if (state == k_EConnectionState_Connected)
			return 1;
		if (state == k_EConnectionState_ClosedByPeer || state == k_EConnectionState_ProblemDetectedLocally)
			return 2;
		return 0;
	}

	// The joining side's current attempt: 0 nothing sent yet, 1 reaching the host, 2 connected, 3 failed, -1 n/a.
	int ConnectStatus(int *ms, int *ping, int *route)
	{
		if (!Messages())
			return -1;
		if (!m_connectTarget)
			return 0;
		if (ms) *ms = (int)(GetTickCount64() - m_connectStart);
		int quality = 0;
		int r = PeerStats(m_connectTarget, ping, &quality, route);
		if (r == 1 || m_connectReplied)
			return 2;
		if (r == 2)
			return 3;
		return 1;
	}
	uint64 m_connectTarget = 0;
	ULONGLONG m_connectStart = 0, m_connectLast = 0;   // m_connectLast: last packet either way with the target
	bool m_connectReplied = false;

	bool Fetch(int ch)
	{
		WatchRelay();
		if (ch < 0 || ch >= k_nChannels)
		{
			if (!m_loggedBadChannel)
			{
				m_loggedBadChannel = true;
				Log("%s: engine read channel %d, outside 0-%d: not supported", Name(), ch, k_nChannels - 1);
			}
			return false;
		}
		if (!(m_polled & (1u << ch)))
		{
			m_polled |= 1u << ch;
			Log("%s: engine reads channel %d", Name(), ch);
		}
		if (!m_pending[ch])
		{
			SteamNetworkingMessage_t *msg = nullptr;
			if (m_msgs->ReceiveMessagesOnChannel(ch, &msg, 1) > 0 && msg)
				m_pending[ch] = msg;
		}
		return m_pending[ch] != nullptr;
	}

	bool IsP2PPacketAvailable(uint32 *pcb, int ch) override
	{
		if (!Messages())
			return m_real->IsP2PPacketAvailable(pcb, ch);
		EnterCriticalSection(&g_lock);
		bool ok = Fetch(ch);
		if (ok && pcb)
			*pcb = (uint32)m_pending[ch]->m_cbSize;
		LeaveCriticalSection(&g_lock);
		return ok;
	}

	bool ReadP2PPacket(void *dest, uint32 cbDest, uint32 *pcb, uint64 *pid, int ch) override
	{
		if (!Messages())
			return m_real->ReadP2PPacket(dest, cbDest, pcb, pid, ch);
		EnterCriticalSection(&g_lock);
		bool ok = Fetch(ch);
		if (ok)
		{
			SteamNetworkingMessage_t *msg = m_pending[ch];
			m_pending[ch] = nullptr;
			uint32 n = (uint32)msg->m_cbSize;
			if (n > cbDest)
			{
				Log("%s: packet of %u bytes cut to the engine's %u-byte buffer", Name(), n, cbDest);
				n = cbDest;
			}
			if (dest && n)
				memcpy(dest, msg->m_pData, n);
			if (pcb)
				*pcb = n;
			uint64 from = SteamIdOf(msg->m_identityPeer);
			if (pid)
				*pid = from;
			if (from == m_connectTarget)
			{
				m_connectReplied = true;
				m_connectLast = GetTickCount64();
			}
			msg->m_pfnRelease(msg);
			NotePeer(from, ch, false, k_EResultOK);
		}
		LeaveCriticalSection(&g_lock);
		return ok;
	}

	bool AcceptP2PSessionWithUser(uint64 id) override
	{
		ISteamNetworkingMessages002 *m = Messages();
		if (!m)
			return m_real->AcceptP2PSessionWithUser(id);
		bool r = m->AcceptSessionWithUser(Ident(id));
		Log("%s: accepted session with %llu: %s", Name(), id, r ? "ok" : "failed");
		return r;
	}

	bool CloseP2PSessionWithUser(uint64 id) override
	{
		ISteamNetworkingMessages002 *m = Messages();
		if (!m)
			return m_real->CloseP2PSessionWithUser(id);
		Log("%s: closing session with %llu", Name(), id);
		ForgetPeer(id);
		if (!m_server && id == m_connectTarget)
		{
			// the visit is over: a rejoin is a new attempt for the connecting panel
			m_connectTarget = 0;
			m_connectReplied = false;
		}
		return m->CloseSessionWithUser(Ident(id));
	}

	bool CloseP2PChannelWithUser(uint64 id, int ch) override
	{
		ISteamNetworkingMessages002 *m = Messages();
		return m ? m->CloseChannelWithUser(Ident(id), ch) : m_real->CloseP2PChannelWithUser(id, ch);
	}

	// Not used by the engine: the original interface answers.
	bool GetP2PSessionState(uint64 id, void *s) override { return m_real->GetP2PSessionState(id, s); }
	bool AllowP2PPacketRelay(bool b) override
	{
		if (Messages())
		{
			Log("%s: engine asked AllowP2PPacketRelay(%d): not needed, Steam's relay network is used", Name(), (int)b);
			return true;
		}
		if (g_mode == 1)
		{
			Log("%s: engine asked AllowP2PPacketRelay(%d): allowed (relay mode)", Name(), (int)b);
			return m_real->AllowP2PPacketRelay(true);
		}
		return m_real->AllowP2PPacketRelay(b);
	}
	uint32 CreateListenSocket(int a, uint32 b, uint16 c, bool d) override { return m_real->CreateListenSocket(a, b, c, d); }
	uint32 CreateP2PConnectionSocket(uint64 a, int b, int c, bool d) override { return m_real->CreateP2PConnectionSocket(a, b, c, d); }
	uint32 CreateConnectionSocket(uint32 a, uint16 b, int c) override { return m_real->CreateConnectionSocket(a, b, c); }
	bool DestroySocket(uint32 a, bool b) override { return m_real->DestroySocket(a, b); }
	bool DestroyListenSocket(uint32 a, bool b) override { return m_real->DestroyListenSocket(a, b); }
	bool SendDataOnSocket(uint32 a, void *b, uint32 c, bool d) override { return m_real->SendDataOnSocket(a, b, c, d); }
	bool IsDataAvailableOnSocket(uint32 a, uint32 *b) override { return m_real->IsDataAvailableOnSocket(a, b); }
	bool RetrieveDataFromSocket(uint32 a, void *b, uint32 c, uint32 *d) override { return m_real->RetrieveDataFromSocket(a, b, c, d); }
	bool IsDataAvailable(uint32 a, uint32 *b, uint32 *c) override { return m_real->IsDataAvailable(a, b, c); }
	bool RetrieveData(uint32 a, void *b, uint32 c, uint32 *d, uint32 *e) override { return m_real->RetrieveData(a, b, c, d, e); }
	bool GetSocketInfo(uint32 a, uint64 *b, int *c, uint32 *d, uint16 *e) override { return m_real->GetSocketInfo(a, b, c, d, e); }
	bool GetListenSocketInfo(uint32 a, uint32 *b, uint16 *c) override { return m_real->GetListenSocketInfo(a, b, c); }
	int GetSocketConnectionType(uint32 a) override { return m_real->GetSocketConnectionType(a); }
	int GetMaxPacketSize(uint32 a) override { return m_real->GetMaxPacketSize(a); }

	ISteamNetworking005 *m_real;

private:
	// First packet each way per peer per channel, and send failures, go to the log (not every packet). The relay
	// state is added to the very first one, since that's when it matters.
	void NotePeer(uint64 id, int ch, bool send, int result)
	{
		if (send && result != k_EResultOK)
		{
			if (m_sendFailLogs < 20)
			{
				m_sendFailLogs++;
				Log("%s: send to %llu on channel %d failed (EResult %d)", Name(), id, ch, result);
			}
			return;
		}
		uint32 bit = (ch >= 0 && ch < 32) ? 1u << ch : 0;
		Peer *p = nullptr;
		for (int i = 0; i < m_nPeers; i++)
			if (m_peers[i].id == id)
				p = &m_peers[i];
		if (!p)
		{
			if (m_nPeers >= 64)
				return;
			p = &m_peers[m_nPeers++];
			p->id = id;
			p->sent = p->got = 0;
		}
		uint32 &seen = send ? p->sent : p->got;
		if (seen & bit)
			return;
		bool first = (p->sent | p->got) == 0;
		seen |= bit;
		int relay = 0;
		if (first && m_utils && SafeRelayStatus(m_utils, &relay))
			Log("%s: first packet %s %llu on channel %d (relay network %s)", Name(), send ? "sent to" : "received from",
				id, ch, AvailabilityName(relay));
		else
			Log("%s: first packet %s %llu on channel %d", Name(), send ? "sent to" : "received from", id, ch);
	}
	void ForgetPeer(uint64 id)
	{
		for (int i = 0; i < m_nPeers; i++)
			if (m_peers[i].id == id)
			{
				m_peers[i] = m_peers[--m_nPeers];
				return;
			}
	}

	enum { k_nChannels = 32 };
	bool m_server;
	bool m_triedMessages = false;
	ISteamNetworkingMessages002 *m_msgs = nullptr;
	ISteamNetworkingUtils004 *m_utils = nullptr;
	int m_relayState = 0;
	bool m_relayReady = false;
	ULONGLONG m_relayStart = 0, m_relayChecked = 0;
	SteamNetworkingMessage_t *m_pending[k_nChannels] = {};
	uint32 m_polled = 0;
	bool m_loggedBadChannel = false;
	struct Peer { uint64 id; uint32 sent, got; } m_peers[64];   // channel bitmasks
	int m_nPeers = 0;
	int m_sendFailLogs = 0;
};

static QoLNetworking *g_player, *g_host;

// ---------------------------------------------------------------------------------------------------------------------
// Callbacks: the modern session events, delivered to the engine's old callback objects
// ---------------------------------------------------------------------------------------------------------------------
class SessionListener : public CCallbackBase
{
public:
	SessionListener(CCallbackBase *engine, int newId, bool server) : m_engine(engine), m_newId(newId), m_server(server)
	{
		m_nCallbackFlags = server ? k_ECallbackFlagsGameServer : 0;
		m_iCallback = newId;
	}
	void RunCallResult(void *, bool, uint64) override {}
	int GetCallbackSizeBytes() override { return (int)sizeof(SteamNetworkingIdentity); }
	void Run(void *pv) override
	{
		const SteamNetworkingIdentity &who = *(const SteamNetworkingIdentity *)pv;
		uint64 id = SteamIdOf(who);
		typedef void (*PFN_Run)(void *self, void *param);
		PFN_Run run = ((PFN_Run *)(*(void ***)m_engine))[1];
		if (m_newId == 1251)
		{
			P2PSessionRequest_t old = { id };
			Log("%s: session request from %llu", m_server ? "host" : "player", id);
			run(m_engine, &old);
		}
		else
		{
			P2PSessionConnectFail_t old = {};
			old.m_steamIDRemote = id;
			old.m_eP2PSessionError = k_EP2PSessionErrorTimeout;
			Log("%s: session with %llu failed", m_server ? "host" : "player", id);
			run(m_engine, &old);
		}
	}
	CCallbackBase *m_engine;
	int m_newId;
	bool m_server;
};

static struct { CCallbackBase *engine; SessionListener *listener; } g_listeners[16];
static int g_nListeners;

extern "C" void SteamAPI_RegisterCallback(CCallbackBase *cb, int id)
{
	if (!Init())
		return;
	o_RegisterCallback(cb, id);
	if (g_off || !cb || (id != 1202 && id != 1203) || g_nListeners >= 16)
		return;
	bool server = (cb->m_nCallbackFlags & k_ECallbackFlagsGameServer) != 0;
	int newId = id == 1202 ? 1251 : 1252;
	SessionListener *l = new SessionListener(cb, newId, server);
	o_RegisterCallback(l, newId);
	EnterCriticalSection(&g_lock);
	g_listeners[g_nListeners].engine = cb;
	g_listeners[g_nListeners].listener = l;
	g_nListeners++;
	LeaveCriticalSection(&g_lock);
	Log("%s: engine registered callback %d; feeding it from modern callback %d", server ? "host" : "player", id, newId);
}

extern "C" void SteamAPI_UnregisterCallback(CCallbackBase *cb)
{
	if (!Init())
		return;
	SessionListener *l = nullptr;
	EnterCriticalSection(&g_lock);
	for (int i = 0; i < g_nListeners; i++)
		if (g_listeners[i].engine == cb)
		{
			l = g_listeners[i].listener;
			g_listeners[i] = g_listeners[--g_nListeners];
			break;
		}
	LeaveCriticalSection(&g_lock);
	if (l)
	{
		o_UnregisterCallback(l);
		delete l;
	}
	o_UnregisterCallback(cb);
}

// The engine gets networking only from these two (and caches the result). A null original stays null.
extern "C" void *SteamNetworking()
{
	if (!Init())
		return nullptr;
	ISteamNetworking005 *real = (ISteamNetworking005 *)o_SteamNetworking();
	if (!real || g_mode == 2)	// relay mode keeps the stand-in, to answer the relay question
		return real;
	EnterCriticalSection(&g_lock);
	if (!g_player || g_player->m_real != real)
	{
		g_player = new QoLNetworking(false, real);
		Log("player: SteamNetworking() replaced");
	}
	LeaveCriticalSection(&g_lock);
	return g_player;
}

extern "C" void *SteamGameServerNetworking()
{
	if (!Init())
		return nullptr;
	ISteamNetworking005 *real = (ISteamNetworking005 *)o_SteamGameServerNetworking();
	if (!real || g_mode == 2)
		return real;
	EnterCriticalSection(&g_lock);
	if (!g_host || g_host->m_real != real)
	{
		g_host = new QoLNetworking(true, real);
		Log("host: SteamGameServerNetworking() replaced");
	}
	LeaveCriticalSection(&g_lock);
	return g_host;
}

// ---------------------------------------------------------------------------------------------------------------------
// Stats for the game's script (through Binaries\Win64\UserCode\QoLNetStats.dll, which UnrealScript can bind to)
// ---------------------------------------------------------------------------------------------------------------------
// A player's connection as the host sees it (the host's game-server side), else as this player sees it.
// Returns 1 connected (ping ms, quality %, route 1 direct / 2 relay), 0 no connection yet, 2 failed, -1 not in use.
extern "C" int QoLNet_Peer(uint64 id, int *ping, int *quality, int *route)
{
	if (!Init() || g_off)
		return -1;
	int r = -1;
	if (g_host)
		r = g_host->PeerStats(id, ping, quality, route);
	if (r != 1 && g_player)
	{
		int r2 = g_player->PeerStats(id, ping, quality, route);
		if (r2 >= 0 && (r < 0 || r2 == 1))
			r = r2;
	}
	return r;
}

// The networking mode this game started with: 0 modern, 1 relay, 2 old; -1 if the original library didn't load.
extern "C" int QoLNet_Mode()
{
	if (!Init())
		return -1;
	return g_mode;
}

// This player's current connection attempt (for the connecting screen): 0 nothing sent yet, 1 reaching the host,
// 2 connected, 3 failed, -1 not in use. ms = time since the first packet to this host.
extern "C" int QoLNet_Connect(int *ms, int *ping, int *route)
{
	if (!Init() || g_off || !g_player)
		return -1;
	EnterCriticalSection(&g_lock);
	int r = g_player->ConnectStatus(ms, ping, route);
	LeaveCriticalSection(&g_lock);
	return r;
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, LPVOID)
{
	if (reason == DLL_PROCESS_ATTACH)
	{
		g_self = inst;
		DisableThreadLibraryCalls(inst);
		InitializeCriticalSection(&g_lock);
		GetModuleFileNameW(inst, g_dir, MAX_PATH);
		wchar_t *slash = wcsrchr(g_dir, L'\\');
		if (slash)
			*slash = 0;
		UnzipModsEarly();
	}
	return TRUE;
}
