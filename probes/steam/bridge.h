#pragma once
#include "loopback.h"
#include "seat.h"

struct Bridge {
    SocketHandle listener = noSocket, fd = noSocket;
    int targetPort = 0;
    Seat seat;
    HSteamNetConnection connection = k_HSteamNetConnection_Invalid;
    std::string incoming, pending;
    unsigned sent = 0, received = 0;
    bool closed = false;

    ~Bridge() {
        if (fd != noSocket) closeSocket(fd);
        if (listener != noSocket) closeSocket(listener);
    }

    bool start(HSteamNetConnection handle, int serverPort) {
        connection = handle;
        targetPort = serverPort;
        // AIR drops unauthenticated sockets after five seconds. Wait for
        // the guest's first frame while they copy their private invitation.
        if (targetPort) return true;
        return openSocket(0);
    }

    bool openSocket(int serverPort) {
        sockaddr_in addr{};
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        addr.sin_port = htons(serverPort);
        auto s = socket(AF_INET, SOCK_STREAM, 0);
        if (s == noSocket) return false;
        if (serverPort) {
            fd = s;
            return connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == 0 && nonblocking(fd);
        }
        listener = s;
        AddressLength length = sizeof(addr);
        if (bind(listener, reinterpret_cast<sockaddr*>(&addr), length) ||
            listen(listener, 1) || getsockname(listener, reinterpret_cast<sockaddr*>(&addr), &length))
            return false;
        if (!nonblocking(listener)) return false;
        std::cout << "ipc=" << ntohs(addr.sin_port) << std::endl;
        return true;
    }

    static int size(const char *data) {
        auto p = reinterpret_cast<const unsigned char*>(data);
        return 256*p[0] + p[1];
    }

    bool pump() {
        if (!connection) return true;
        auto *net = SteamNetworkingSockets();
        SteamNetworkingMessage_t *msg = nullptr;
        int n = net->ReceiveMessagesOnConnection(connection, &msg, 1);
        if (n < 0) return false;
        if (n) {
            auto *bytes = static_cast<const char*>(msg->m_pData);
            bool valid = msg->m_cbSize >= 3 && msg->m_cbSize <= 258 &&
                         size(bytes) == msg->m_cbSize-2 && pending.size()+msg->m_cbSize <= 4096;
            if (valid) {
                std::string packet(bytes, msg->m_cbSize);
                if (!seat.session.empty()) valid = seat.translate(packet, true);
                if (valid && pending.size()+packet.size() <= 4096) pending += packet;
                else valid = false;
            }
            msg->Release();
            if (!valid) return false;
            ++received;
        }
        if (fd == noSocket && targetPort) {
            if (pending.empty()) return true;
            if (!openSocket(targetPort)) return false;
        }
        if (fd == noSocket) {
            fd = accept(listener, nullptr, nullptr);
            if (fd == noSocket) return wouldBlock();
            closeSocket(listener);
            listener = noSocket;
            if (!nonblocking(fd)) return false;
        }
        char buf[1024];
        auto count = recv(fd, buf, sizeof(buf), 0);
        if (count == 0) { closed = true; return incoming.empty() && pending.empty(); }
        if (count < 0 && !wouldBlock()) return false;
        if (count > 0) incoming.append(buf, count);
        while (incoming.size() >= 2) {
            unsigned len = size(incoming.data());
            if (!len || len > 256) return false;
            if (incoming.size() < len+2) break;
            std::string packet = incoming.substr(0, len+2);
            if (!targetPort && (!seat.nonce.empty() || seat.authenticated) &&
                !seat.translate(packet, false)) return false;
            if (net->SendMessageToConnection(connection, packet.data(), packet.size(),
                k_nSteamNetworkingSend_Reliable, nullptr) != k_EResultOK) return false;
            incoming.erase(0, len+2);
            ++sent;
        }
        if (!pending.empty()) {
            auto wrote = send(fd, pending.data(), pending.size(), sendFlags);
            if (wrote < 0 && !wouldBlock()) return false;
            if (wrote > 0) pending.erase(0, wrote);
        }
        return true;
    }
};
