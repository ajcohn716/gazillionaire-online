// Local two-owner experiment. Supply the real application context via Steam.
#include "loopback.h"
#include <steam/steam_api.h>
#include <steam/steam_api_flat.h>
#include <steam/isteamnetworkingsockets.h>
#include <steam/isteamnetworkingutils.h>
#include <chrono>
#include <iostream>
#include <string>
#include <thread>
using namespace std::chrono_literals;

#include "bridge.h"
#include "invite.h"

struct Probe {
    bool bridge = false, direct = false;
    const char *tag() const { return direct ? "seat-v2" : "v1"; }
    unsigned lastFrames = 0;
    int port = 0;
    Bridge hostPipe, clientPipe;
    CSteamID lobby, peer;
    HSteamListenSocket listener = k_HSteamListenSocket_Invalid;
    HSteamNetConnection link = k_HSteamNetConnection_Invalid;
    bool failed = false, done = false, local = false;
    HSteamNetConnection outgoing = k_HSteamNetConnection_Invalid;
    CCallResult<Probe, LobbyCreated_t> created;
    CCallResult<Probe, LobbyMatchList_t> matches;
    CCallResult<Probe, LobbyEnter_t> entered;
    STEAM_CALLBACK(Probe, changed, SteamNetConnectionStatusChangedCallback_t);
    STEAM_CALLBACK(Probe, invited, GameLobbyJoinRequested_t);
    bool awaitingInvite = false;
    Invite invitation;

    bool isFriend(CSteamID id) const {
        return id.IsValid() && id.BIndividualAccount() && SteamFriends() &&
            SteamFriends()->HasFriend(id, k_EFriendFlagImmediate);
    }

    void reportRoute(HSteamNetConnection handle) {
        SteamNetConnectionInfo_t info{};
        if (!SteamNetworkingSockets()->GetConnectionInfo(handle, &info) ||
            info.m_eState != k_ESteamNetworkingConnectionState_Connected) return;
        const bool viaRelay = info.m_nFlags & k_nSteamNetworkConnectionInfoFlags_Relayed;
        const bool loop = info.m_nFlags & k_nSteamNetworkConnectionInfoFlags_LoopbackBuffers;
        std::cout << "route=" << (local || loop ? "local" : viaRelay ?
            (info.m_idPOPRelay ? "SDR" : "relayed-unspecified") : "direct")
            << " relayPOP=" << (info.m_idPOPRelay ? SteamNetworkingPOPIDRender(info.m_idPOPRelay).c_str() : "none")
            << " flags=" << info.m_nFlags << std::endl;
    }

    ~Probe() {
        if (outgoing) SteamNetworkingSockets()->CloseConnection(outgoing, 0, nullptr, false);
        if (link) SteamNetworkingSockets()->CloseConnection(link, 0, nullptr, done);
        if (listener) SteamNetworkingSockets()->CloseListenSocket(listener);
        if (lobby.IsValid()) SteamMatchmaking()->LeaveLobby(lobby);
    }
    void host(bool publicLobby) {
        created.Set(SteamMatchmaking()->CreateLobby(direct && !local ? k_ELobbyTypePrivate : publicLobby ? k_ELobbyTypePublic :
            k_ELobbyTypeFriendsOnly, 2), this, &Probe::onCreated);
    }
    void onCreated(LobbyCreated_t *r, bool io) {
        if (io || r->m_eResult != k_EResultOK) { failed = true; return; }
        lobby = CSteamID(r->m_ulSteamIDLobby);
        listener = SteamNetworkingSockets()->CreateListenSocketP2P(0, 0, nullptr);
        failed = !listener || !SteamMatchmaking()->SetLobbyData(lobby, "gaz_probe", tag())
            || !SteamMatchmaking()->SetLobbyData(lobby, "gaz_host",
                std::to_string(SteamAPI_ISteamUser_GetSteamID(SteamUser())).c_str());
        std::cout << "lobby=" << lobby.ConvertToUint64() << " listener=" << listener << std::endl;
        if (!failed && local) {
            SteamNetworkingIdentity target{};
            target.SetSteamID(peer);
            outgoing = SteamNetworkingSockets()->ConnectP2P(target, 0, 0, nullptr);
            std::cout << "self ConnectP2P=" << outgoing << std::endl;
            failed = !outgoing;
        } else if (!failed && direct) {
            failed = !SteamMatchmaking()->InviteUserToLobby(lobby, peer);
            if (!failed) std::cout << "Invitation requested. Waiting for your friend." << std::endl;
        } else if (!failed && SteamFriends()) SteamFriends()->ActivateGameOverlayInviteDialog(lobby);
    }
    void discover() {
        auto *mm = SteamMatchmaking();
        mm->AddRequestLobbyListStringFilter("gaz_probe", tag(), k_ELobbyComparisonEqual);
        mm->AddRequestLobbyListStringFilter("gaz_host", std::to_string(peer.ConvertToUint64()).c_str(),
            k_ELobbyComparisonEqual);
        mm->AddRequestLobbyListDistanceFilter(k_ELobbyDistanceFilterWorldwide);
        matches.Set(mm->RequestLobbyList(), this, &Probe::onMatches);
    }
    void onMatches(LobbyMatchList_t *r, bool io) {
        if (io) { std::cerr << "Lobby search I/O error\n"; failed = true; return; }
        std::cout << "Matching lobbies: " << r->m_nLobbiesMatching << std::endl;
        for (uint32 i=0; i<r->m_nLobbiesMatching; ++i) {
            CSteamID id(SteamAPI_ISteamMatchmaking_GetLobbyByIndex(SteamMatchmaking(), i));
            join(id);
            return;
        }
        failed = true;
    }
    void join(CSteamID id) {
        entered.Set(SteamMatchmaking()->JoinLobby(id), this, &Probe::onJoined);
    }
    void onJoined(LobbyEnter_t *r, bool io) {
        if (io || r->m_EChatRoomEnterResponse != k_EChatRoomEnterResponseSuccess) {
            failed = true; return;
        }
        lobby = CSteamID(r->m_ulSteamIDLobby);
        auto owner = SteamAPI_ISteamMatchmaking_GetLobbyOwner(SteamMatchmaking(), lobby.ConvertToUint64());
        if (owner != peer.ConvertToUint64() ||
            (invitation.sender && !invitation.matches(r->m_ulSteamIDLobby, owner, isFriend(peer))) ||
            std::string(SteamMatchmaking()->GetLobbyData(lobby, "gaz_probe")) != tag()) {
            failed = true; return;
        }
        std::cout << "Verified lobby owner" << std::endl;
        SteamNetworkingIdentity target{};
        target.SetSteamID(peer);
        link = SteamNetworkingSockets()->ConnectP2P(target, 0, 0, nullptr);
        std::cout << "joined, ConnectP2P=" << link << std::endl;
        failed = !link;
    }
    void send(HSteamNetConnection socket, char c) {
        if (SteamNetworkingSockets()->SendMessageToConnection(socket, &c, 1,
            k_nSteamNetworkingSend_Reliable, nullptr) != k_EResultOK) failed = true;
    }
    void poll() {
        SteamAPI_RunCallbacks();
        if (failed) return;
        if (bridge) {
            failed = !hostPipe.pump() || !clientPipe.pump();
            const unsigned frames = hostPipe.received + clientPipe.received;
            if (frames && (!lastFrames || frames >= lastFrames + 100)) {
                reportRoute(link);
                std::cout << "receivedFrames=" << frames << std::endl;
                lastFrames = frames;
            }
            if (clientPipe.closed || hostPipe.closed) {
                done = true;
                std::cout << "IPC sent/received: host " << hostPipe.sent << "/" << hostPipe.received
                          << ", client " << clientPipe.sent << "/" << clientPipe.received << std::endl;
                if (!frames || (local && (!hostPipe.sent || !clientPipe.sent ||
                    hostPipe.sent != clientPipe.received || clientPipe.sent != hostPipe.received)))
                    failed = true;
            }
            return;
        }
        if (link) receive(link, listener != 0);
        if (outgoing) receive(outgoing, false);
    }
    void receive(HSteamNetConnection socket, bool server) {
        SteamNetworkingMessage_t *msg = nullptr;
        int n = SteamNetworkingSockets()->ReceiveMessagesOnConnection(socket, &msg, 1);
        if (n < 0) failed = true;
        if (n != 1) return;
        reportRoute(socket);
        char value = msg->m_cbSize == 1 ? *static_cast<char*>(msg->m_pData) : 0;
        msg->Release();
        if (server && value == 'Q') send(socket, 'R');
        else if (!server && value == 'R') { send(socket, 'A'); done = !failed && !local; }
        else if (server && value == 'A') done = true;
        else failed = true;
    }
};

void Probe::invited(GameLobbyJoinRequested_t *ev) {
    if (!awaitingInvite || !ev->m_steamIDLobby.IsValid() || !ev->m_steamIDLobby.IsLobby()) return;
    auto sender = ev->m_steamIDFriend;
    if (!invitation.accept(sender.ConvertToUint64(), ev->m_steamIDLobby.ConvertToUint64(),
                           SteamAPI_ISteamUser_GetSteamID(SteamUser()), isFriend(sender))) return;
    peer = sender;
    awaitingInvite = false;
    std::cout << "Invitation accepted from expected Steam friend" << std::endl;
    join(ev->m_steamIDLobby);
}

void Probe::changed(SteamNetConnectionStatusChangedCallback_t *ev) {
    auto &info = ev->m_info;
    auto *net = SteamNetworkingSockets();
    if (listener && info.m_hListenSocket == listener &&
        info.m_eState == k_ESteamNetworkingConnectionState_Connecting) {
        bool member = false;
        auto *mm = SteamMatchmaking();
        for (int i=0; i<mm->GetNumLobbyMembers(lobby); ++i)
            member |= SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex(mm, lobby.ConvertToUint64(), i) == peer.ConvertToUint64();
        if (link || !member || info.m_identityRemote.GetSteamID() != peer ||
            net->AcceptConnection(ev->m_hConn) != k_EResultOK) {
            net->CloseConnection(ev->m_hConn, 0, "unexpected peer", false);
            return;
        }
        link = ev->m_hConn;
    }
    if (link != ev->m_hConn && outgoing != ev->m_hConn) return;
    std::cout << "state=" << info.m_eState << " relayPOP=" << info.m_idPOPRelay << std::endl;
    if (info.m_eState == k_ESteamNetworkingConnectionState_Connected) {
        if (invitation.sender && (info.m_identityRemote.GetSteamID() != peer ||
            !invitation.matches(lobby.ConvertToUint64(),
                SteamAPI_ISteamMatchmaking_GetLobbyOwner(SteamMatchmaking(), lobby.ConvertToUint64()),
                isFriend(peer)))) {
            failed = true;
            return;
        }
        reportRoute(ev->m_hConn);
    }
    if (bridge && info.m_eState == k_ESteamNetworkingConnectionState_Connected) {
        if (listener && ev->m_hConn == link) failed = !hostPipe.start(link, port);
        else failed = !clientPipe.start(ev->m_hConn, 0);
        return;
    }
    if (info.m_eState == k_ESteamNetworkingConnectionState_Connected && (!listener || outgoing == ev->m_hConn)) send(ev->m_hConn, 'Q');
    if (info.m_eState == k_ESteamNetworkingConnectionState_ClosedByPeer ||
        info.m_eState == k_ESteamNetworkingConnectionState_ProblemDetectedLocally) {
        std::cerr << info.m_szEndDebug << std::endl;
        failed = !done;
    }
}

int main(int argc, char **argv) {
    SocketRuntime runtime;
    if (!runtime.ready) return 3;
    if (!SteamAPI_Init()) { std::cerr << "SteamAPI_Init failed\n"; return 1; }
    struct Cleanup { ~Cleanup() { SteamAPI_Shutdown(); } } cleanup;
    if (!SteamUtils() || SteamUtils()->GetAppID() != 1169100 || !SteamUser() ||
        !SteamUser()->BLoggedOn() || !SteamApps() || !SteamApps()->BIsSubscribedApp(1169100) ||
        SteamApps()->BIsSubscribedFromFamilySharing() || SteamApps()->BIsSubscribedFromFreeWeekend()) {
        std::cerr << "Wrong app, offline, or no qualifying subscription\n"; return 2;
    }
    // Avoid compiler-specific C++ conventions for returning CSteamID by value.
    CSteamID me(SteamAPI_ISteamUser_GetSteamID(SteamUser()));
    if (!me.IsValid() || SteamAPI_ISteamApps_GetAppOwner(SteamApps()) != me.ConvertToUint64()) return 2;
    std::cout << "SteamID=" << me.ConvertToUint64() << std::endl;
    if (!SteamNetworkingSockets() || !SteamNetworkingUtils() || !SteamMatchmaking()) return 3;
    SteamNetworkingUtils()->InitRelayNetworkAccess();
    Probe p;
    std::string mode = argc > 1 ? argv[1] : "status";
    if (mode == "friends") {
        auto *friends = SteamFriends();
        if (!friends) return 3;
        int count = friends->GetFriendCount(k_EFriendFlagImmediate);
        if (count < 0) return 3;
        const char hex[] = "0123456789abcdef";
        for (int i=0; i<count && i<4096; ++i) {
            CSteamID id(SteamAPI_ISteamFriends_GetFriendByIndex(friends, i, k_EFriendFlagImmediate));
            if (!id.IsValid() || !id.BIndividualAccount()) continue;
            const char *name = friends->GetFriendPersonaName(id);
            std::cout << "friend=" << id.ConvertToUint64() << " ";
            for (int j=0; name && name[j] && j<128; ++j) {
                unsigned char c = name[j];
                std::cout << hex[c>>4] << hex[c&15];
            }
            std::cout << std::endl;
        }
        return 0;
    }
    const bool automatic = mode == "seat-listen";
    if (automatic) {
        if (argc != 2 || !SteamFriends()) return 4;
        mode = "seat-invite";
    }
    if (mode == "seat-host" || mode == "seat-invite" || mode == "seat-self") {
        p.direct = true;
        mode = "bridge-" + mode.substr(5);
        char line[100];
        if (mode != "bridge-invite" &&
            (!std::cin.getline(line, sizeof(line)) || !p.hostPipe.seat.select(line))) return 4;
        if (mode != "bridge-host") {
            if (!std::cin.getline(line, sizeof(line)) || !Seat::token(line)) return 4;
            p.clientPipe.seat.nonce = line;
        }
    }
    if (mode == "bridge-self" || mode == "bridge-host" || mode == "bridge-join" ||
        mode == "bridge-invite" || mode == "bridge-discover") {
        p.bridge = true;
        mode = mode.substr(7);
        if (mode == "host" || mode == "self") {
            if (argc != (mode == "self" ? 3 : 4)) return 4;
            try { p.port = std::stoi(argv[argc-1]); } catch (const std::exception &) { return 4; }
            if (p.port < 1024 || p.port > 65535) return 4;
        }
    }
    std::string partner, lobbyID;
    if (mode == "guide") {
        std::cout << "Exchange SteamIDs privately. Choose a test:\n"
                     "  host      friends-only lobby and invite overlay\n"
                     "  invite    wait for an invitation from the host\n"
                     "  discover  find the host by lobby search\n"
                     "  join      enter a lobby number manually\n"
                     "  status    test relay readiness only\n> " << std::flush;
        if (!(std::cin >> mode)) return 4;
        if (mode != "status") {
            if (mode != "host" && mode != "invite" && mode != "discover" && mode != "join") return 4;
            std::cout << "Other player's SteamID: " << std::flush;
            if (!(std::cin >> partner)) return 4;
            if (mode == "join") {
                std::cout << "Lobby number: " << std::flush;
                if (!(std::cin >> lobbyID)) return 4;
            }
        }
    }
    if (automatic) {
        p.awaitingInvite = true;
        std::cout << "Listening for Steam invitations" << std::endl;
    } else if (mode == "self") {
        p.local = true;
        p.peer = me;
        p.host(false);
    } else if (mode != "status") {
        if (argc < 3 && partner.empty()) return 4;
        try {
            if (partner.empty()) partner = argv[2];
            if (partner.size() != 17 || partner.find_first_not_of("0123456789") != std::string::npos) return 4;
            p.peer = CSteamID(std::stoull(partner));
            if (!p.peer.IsValid() || p.peer == me || !p.peer.BIndividualAccount()) return 4;
            if (p.direct && !p.isFriend(p.peer)) return 4;
            if (mode == "host" || mode == "public") p.host(mode == "public");
            else if (mode == "discover") p.discover();
            else if (mode == "invite") {
                p.invitation.filter = p.peer.ConvertToUint64();
                p.awaitingInvite = true;
                std::cout << "Waiting for invitation. Accept it in Steam." << std::endl;
            } else if (mode == "join" && (argc == 4 || !lobbyID.empty())) {
                if (lobbyID.empty()) lobbyID = argv[3];
                if (lobbyID.find_first_not_of("0123456789") != std::string::npos) return 4;
                CSteamID id(std::stoull(lobbyID));
                if (!id.IsLobby()) return 4;
                p.join(id);
            }
            else return 4;
        } catch (const std::exception &) { return 4; }
    }
    auto deadline = std::chrono::steady_clock::now() + (mode == "status" ? 15s : p.local ? 25s : 180s);
    if (p.bridge && p.local) deadline = std::chrono::steady_clock::now() + 600s;
    bool established = false;
    int last = -999;
    while (!p.failed && !p.done && std::chrono::steady_clock::now() < deadline) {
        // An idle launcher can wait indefinitely. Start the three-minute
        // connection deadline only when the player accepts in Steam.
        if (automatic && p.awaitingInvite) deadline = std::chrono::steady_clock::now() + 180s;
        p.poll();
        if (p.bridge && !p.local && !established && (p.hostPipe.connection || p.clientPipe.connection)) {
            established = true;
            deadline = std::chrono::steady_clock::now() + 12h;
        }
        SteamRelayNetworkStatus_t status{};
        int availability = SteamNetworkingUtils()->GetRelayNetworkStatus(&status);
        if (last != availability) std::cout << "relay=" << availability << " " << status.m_debugMsg << std::endl;
        last = availability;
        if (mode == "status" && last == k_ESteamNetworkingAvailability_Current) return 0;
        std::this_thread::sleep_for(automatic && p.awaitingInvite ? 100ms : 10ms);
    }
    if (!p.done || p.failed) {
        std::cerr << (p.failed ? "Lobby or connection failed" : "Timed out waiting for peer") << std::endl;
        return 5;
    }
    std::cout << "Reliable exchange complete\n";
    for (int i=0; i<100; ++i) { SteamAPI_RunCallbacks(); std::this_thread::sleep_for(10ms); }
    return 0;
}
