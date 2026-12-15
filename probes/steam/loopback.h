#pragma once
// Nonblocking, single-client loopback endpoints on both platforms.
#ifdef _WIN32
#include <winsock2.h>
using SocketHandle = SOCKET;
constexpr SocketHandle noSocket = INVALID_SOCKET;
struct SocketRuntime {
    WSADATA data{};
    bool ready = WSAStartup(MAKEWORD(2, 2), &data) == 0;
    ~SocketRuntime() { if (ready) WSACleanup(); }
};
inline bool wouldBlock() {
    int e = WSAGetLastError();
    return e == WSAEWOULDBLOCK || e == WSAEINTR;
}
inline void closeSocket(SocketHandle s) { closesocket(s); }
inline bool nonblocking(SocketHandle s) {
    u_long on = 1;
    return ioctlsocket(s, FIONBIO, &on) == 0;
}
constexpr int sendFlags = 0;
using AddressLength = int;
#else
#include <arpa/inet.h>
#include <cerrno>
#include <fcntl.h>
#include <unistd.h>
using SocketHandle = int;
constexpr SocketHandle noSocket = -1;
struct SocketRuntime { bool ready = true; };
inline bool wouldBlock() { return errno == EAGAIN || errno == EINTR || errno == EWOULDBLOCK; }
inline void closeSocket(SocketHandle s) { close(s); }
inline bool nonblocking(SocketHandle s) {
    int flags = fcntl(s, F_GETFL);
    return flags != -1 && fcntl(s, F_SETFD, FD_CLOEXEC) == 0 &&
           fcntl(s, F_SETFL, flags | O_NONBLOCK) == 0;
}
constexpr int sendFlags = MSG_NOSIGNAL;
using AddressLength = socklen_t;
#endif
