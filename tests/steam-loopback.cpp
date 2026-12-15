// Exercise actual platform sockets with an in-memory reliable message queue.
// This test has no Steam login, lobby, SDK or external network dependency.
#include <cassert>
#include "../probes/steam/invite.h"
#include <chrono>
#include <deque>
#include <iostream>
#include <string>
#include <thread>
using HSteamNetConnection = int;
constexpr int k_HSteamNetConnection_Invalid = 0, k_nSteamNetworkingSend_Reliable = 8, k_EResultOK = 1;
struct SteamNetworkingMessage_t {
    std::string data;
    const char *m_pData;
    int m_cbSize;
    explicit SteamNetworkingMessage_t(std::string s) : data(s), m_pData(data.data()), m_cbSize(int(s.size())) {}
    void Release() { delete this; }
};
struct Queue {
    std::deque<std::string> inbox[3];
    int SendMessageToConnection(int id, const char *bytes, size_t length, int flags, void *) {
        assert(flags == k_nSteamNetworkingSend_Reliable);
        inbox[3-id].emplace_back(bytes,length);
        return k_EResultOK;
    }
    int ReceiveMessagesOnConnection(int id, SteamNetworkingMessage_t **out, int) {
        if (inbox[id].empty()) return 0;
        *out = new SteamNetworkingMessage_t(inbox[id].front());
        inbox[id].pop_front();
        return 1;
    }
} messages;
Queue *SteamNetworkingSockets() { return &messages; }
#include "../probes/steam/bridge.h"

std::string packet(std::string s) {
    return std::string(1,char(s.size() >> 8)) + char(s.size()) + s;
}
int port(SocketHandle fd) {
    sockaddr_in addr{};
    AddressLength len = sizeof(addr);
    assert(getsockname(fd, reinterpret_cast<sockaddr*>(&addr), &len) == 0);
    assert(addr.sin_addr.s_addr == htonl(INADDR_LOOPBACK));
    return ntohs(addr.sin_port);
}
int main() {
    Invite choice;
    assert(!choice.accept(1, 42, 1, true));   // self
    assert(!choice.accept(2, 42, 1, false));  // not a friend
    assert(!choice.accept(2, 0, 1, true));
    assert(!choice.matches(42, 2, true));
    assert(choice.accept(2, 42, 1, true));
    assert(!choice.accept(3, 43, 1, true));   // already pinned
    assert(!choice.matches(43, 2, true) && !choice.matches(42, 3, true));
    assert(!choice.matches(42, 2, false) && choice.matches(42, 2, true));
    Invite fixed;
    fixed.filter = 3;
    assert(!fixed.accept(2, 42, 1, true) && fixed.accept(3, 42, 1, true));
    SocketRuntime runtime;
    assert(runtime.ready);
    const std::string session(48,'a'), key(48,'b'), nonce(48,'c');
    Bridge air, host, guest, player;
    assert(!host.seat.select("invalid"));
    assert(host.seat.select(session+" "+key));
    guest.seat.nonce = nonce;
    std::string wrong = packet("2 steam hello "+key), early = packet("2 steam ready");
    assert(!guest.seat.translate(wrong,false) && !host.seat.translate(early,true));
    assert(air.openSocket(0) && host.start(1,port(air.listener)) && guest.start(2,0));
    assert(guest.pump() && host.pump() && host.fd == noSocket);
    assert(player.openSocket(port(guest.listener)));
    auto request = packet("2 steam hello "+nonce);
    assert(send(player.fd, request.data(), 1, sendFlags)==1);
    assert(guest.pump() && messages.inbox[1].empty());
    assert(send(player.fd, request.data()+1, int(request.size()-1), sendFlags)==int(request.size()-1));
    auto wait = [&](auto predicate) {
        for (int i=0;i<500;++i) {
            if (predicate()) return;
            std::this_thread::sleep_for(std::chrono::milliseconds(5));
        }
        assert(false);
    };
    wait([&]{assert(guest.pump()); return !messages.inbox[1].empty();});
    assert(messages.inbox[1].front() == packet("2 steam hello"));
    assert(host.pump());
    air.fd = accept(air.listener,nullptr,nullptr);
    assert(air.fd != noSocket && nonblocking(air.fd));
    auto expect = [&](SocketHandle fd, std::string body) {
        std::string got;
        wait([&]{
            assert(guest.pump() && host.pump());
            char buf[258];
            int n = recv(fd,buf,sizeof(buf),0);
            if(n>0) got.append(buf,n);
            else assert(n<0 && wouldBlock());
            return got.size() >= body.size()+2;
        });
        assert(got == packet(body));
    };
    expect(air.fd,"2 "+session+" hello "+key);
    auto reply = packet("2 lobby 1 2 1 1");
    assert(send(air.fd,reply.data(),int(reply.size()),sendFlags)==int(reply.size()));
    expect(player.fd,"2 lobby 1 2 1 1");
    auto ready = packet("2 steam ready");
    assert(send(player.fd,ready.data(),int(ready.size()),sendFlags)==int(ready.size()));
    expect(air.fd,"2 "+session+" ready");
    messages.inbox[1].push_back(packet("2 steam hello"));
    assert(!host.pump());
    messages.inbox[1].push_back(packet(std::string(257,'x')));
    assert(!host.pump());
    std::cout << "PASS loopback, fragmented hello, hidden credentials, reply, ready, rejection" << std::endl;
}
