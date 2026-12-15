#pragma once
// Linux experiment. Each endpoint maps a single local byte stream to one
// authenticated Steam connection. No simulation code or token logging.
#include <arpa/inet.h>
#include <cerrno>
#include <fcntl.h>
#include <unistd.h>
#include <string>

struct Bridge {
    int listener = -1, fd = -1, targetPort = 0;
    HSteamNetConnection connection = k_HSteamNetConnection_Invalid;
    std::string incoming, pending;
    unsigned sent = 0, received = 0;
    bool closed = false;

    ~Bridge() {
        if (fd >= 0) close(fd);
        if (listener >= 0) close(listener);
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
        int s = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
        if (s < 0) return false;
        if (serverPort) {
            fd = s;
            return connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == 0;
        }
        listener = s;
        socklen_t length = sizeof(addr);
        if (bind(listener, reinterpret_cast<sockaddr*>(&addr), length) ||
            listen(listener, 1) || getsockname(listener, reinterpret_cast<sockaddr*>(&addr), &length))
            return false;
        int flags = fcntl(listener, F_GETFL);
        if (flags == -1 || fcntl(listener, F_SETFL, flags | O_NONBLOCK) == -1) return false;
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
            if (valid) pending.append(bytes, msg->m_cbSize);
            msg->Release();
            if (!valid) return false;
            ++received;
        }
        if (fd < 0 && targetPort) {
            if (pending.empty()) return true;
            if (!openSocket(targetPort)) return false;
        }
        if (fd < 0) {
            fd = accept4(listener, nullptr, nullptr, SOCK_CLOEXEC);
            if (fd < 0) return errno == EAGAIN || errno == EINTR;
            close(listener);
            listener = -1;
        }
        char buf[1024];
        auto count = recv(fd, buf, sizeof(buf), MSG_DONTWAIT);
        if (count == 0) { closed = true; return incoming.empty() && pending.empty(); }
        if (count < 0 && errno != EAGAIN && errno != EINTR) return false;
        if (count > 0) incoming.append(buf, count);
        while (incoming.size() >= 2) {
            unsigned len = size(incoming.data());
            if (!len || len > 256) return false;
            if (incoming.size() < len+2) break;
            if (net->SendMessageToConnection(connection, incoming.data(), len+2,
                k_nSteamNetworkingSend_Reliable, nullptr) != k_EResultOK) return false;
            incoming.erase(0, len+2);
            ++sent;
        }
        if (!pending.empty()) {
            auto wrote = send(fd, pending.data(), pending.size(), MSG_DONTWAIT | MSG_NOSIGNAL);
            if (wrote < 0 && errno != EAGAIN && errno != EINTR) return false;
            if (wrote > 0) pending.erase(0, wrote);
        }
        return true;
    }
};
