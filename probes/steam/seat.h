#pragma once
#include <string>

// Only the host can substitute the selected AIR seat. Neither its reusable
// invitation nor the one-use guest launch nonce belongs in Steam messages.
struct Seat {
    std::string session, key, nonce;
    bool authenticated = false;

    static bool token(const std::string &s) {
        return s.size() == 48 && s.find_first_not_of("0123456789abcdef") == std::string::npos;
    }

    bool select(const std::string &suffix) {
        if (suffix.size() != 97 || suffix[48] != ' ' ||
            !token(suffix.substr(0,48)) || !token(suffix.substr(49))) return false;
        session = suffix.substr(0,48);
        key = suffix.substr(49);
        return true;
    }

    bool translate(std::string &frame, bool host) {
        if (frame.size() < 3 || frame.size() > 258) return false;
        for (size_t i=2; i<frame.size(); ++i)
            if (frame[i] < 32 || frame[i] > 126) return false;
        if (frame.compare(2, 8, "2 steam ") != 0) return false;
        std::string command = frame.substr(10);
        if (!authenticated) {
            if (host) {
                if (key.empty() || command != "hello") return false;
                command += " " + key;
            } else {
                if (!token(nonce) || command != "hello " + nonce) return false;
                command = "hello";
                nonce.clear();
            }
            authenticated = true;
        } else if (command.empty() || command.compare(0,5,"hello") == 0) return false;
        std::string body = "2 " + (host ? session : "steam") + " " + command;
        if (body.size() > 256) return false;
        frame.resize(2);
        frame[0] = char(body.size() >> 8);
        frame[1] = char(body.size());
        frame += body;
        return true;
    }
};
