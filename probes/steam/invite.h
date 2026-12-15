#pragma once
#include <cstdint>

// The accepted Steam callback pins a single friend and lobby. Ignore other
// requests until a fresh listener starts. A zero filter means no preselection.
struct Invite {
    uint64_t filter = 0, sender = 0, lobby = 0;

    bool accept(uint64_t from, uint64_t room, uint64_t self, bool friendNow) {
        if (sender || !from || !room || from == self || !friendNow || (filter && filter != from))
            return false;
        sender = from;
        lobby = room;
        return true;
    }

    bool matches(uint64_t room, uint64_t owner, bool friendNow) const {
        return sender && lobby == room && sender == owner && friendNow;
    }
};
