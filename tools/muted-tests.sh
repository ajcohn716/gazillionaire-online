# Source only in Wine test processes. No desktop mixer changes.
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:+$WINEDLLOVERRIDES;}winepulse.drv,winealsa.drv,mscoree="
