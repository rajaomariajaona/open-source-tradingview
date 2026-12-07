# syntax=docker/dockerfile:1
# Build context: repo root.  Use `docker compose up -d --build` (see docker/compose.yaml).
# MT5 install logic after gmag11/MetaTrader5-Docker (MIT).
FROM archlinux:base
# Pinned Arch snapshot: its Wine (11.22) passes the MT5 installer's debugger check;
# WineHQ stable 11.0 does not. Move the date only after checking MT5 on the new Wine.
ARG ARCH_SNAPSHOT=2026/11/29
RUN echo "Server = https://archive.archlinux.org/repos/${ARCH_SNAPSHOT}/\$repo/os/\$arch" \
        > /etc/pacman.d/mirrorlist
# Package downloads are kept in a BuildKit cache mount, so a rebuild does not fetch them again.
# wine depends on ntsync-autoload, which pulls a whole kernel; a container uses the host's.
RUN --mount=type=cache,target=/var/cache/pacman/pkg,sharing=locked \
    pacman -Syyuu --noconfirm --needed --assume-installed ntsync-autoload \
        wine tigervnc python socat openssh \
    && useradd -m -u 1000 -U -s /bin/bash abc \
    && mkdir -p /run/sshd
ADD https://github.com/novnc/noVNC/archive/refs/tags/v1.5.0.tar.gz /tmp/novnc.tar.gz
ADD https://github.com/novnc/websockify/archive/refs/tags/v0.12.0.tar.gz /tmp/websockify.tar.gz
RUN mkdir -p /opt/mt5 /opt/novnc /opt/websockify \
    && tar -xzf /tmp/novnc.tar.gz -C /opt/novnc --strip-components=1 \
    && tar -xzf /tmp/websockify.tar.gz -C /opt/websockify --strip-components=1 \
    && rm /tmp/novnc.tar.gz /tmp/websockify.tar.gz
ENV WINEPREFIX=/config/.wine WINEDEBUG=-all DISPLAY=:1
ADD --chmod=644 https://download.mql5.com/cdn/web/metaquotes.software.corp/mt5/mt5setup.exe /opt/mt5/mt5setup.exe
COPY --chmod=755 bridge/mt5_bridge.py /opt/mt5/mt5_bridge.py
COPY --chmod=755 docker/entrypoint.sh docker/mt5-setup.sh /opt/mt5/
# 6080: noVNC, 2222: sshd, 22347: socat to the terminal's MCP server on 127.0.0.1:22346.
EXPOSE 6080 2222 22347
ENTRYPOINT ["/opt/mt5/entrypoint.sh"]
