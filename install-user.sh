#!/bin/bash
# Część użytkownika. Uruchom BEZ sudo: ./install-user.sh
set -euo pipefail
cd "$(dirname "$0")"
[ "$(id -u)" -ne 0 ] || { echo "Uruchom bez sudo."; exit 1; }

U=~/.config/systemd/user
mkdir -p "$U" ~/.local/bin ~/.local/share/applications
install -m 644 router.slice router-keepalive.service "$U/"
install -m 755 via-router ~/.local/bin/via-router
systemctl --user daemon-reload
systemctl --user enable --now router-keepalive.service

# Skróty .desktop Claude Desktop i Antigravity: kopia lokalna z via-router przed Exec
for f in /usr/share/applications/*.desktop ~/.local/share/applications/*.desktop; do
    [ -f "$f" ] || continue
    grep -qiE '^Name=.*(claude|antigravity)' "$f" || continue
    dst=~/.local/share/applications/$(basename "$f")
    [ "$f" = "$dst" ] || cp "$f" "$dst"
    if ! grep -q 'via-router' "$dst"; then
        sed -i -E "s|^Exec=|Exec=$HOME/.local/bin/via-router |" "$dst"
        echo "Skrót przerobiony: $dst"
    fi
done
update-desktop-database ~/.local/share/applications 2>/dev/null || true

# Claude Code w terminalu
if ! grep -q '# netsplit' ~/.zshrc 2>/dev/null; then
    printf '\n# netsplit\nalias claude="via-router claude"\n' >> ~/.zshrc
    echo "Dodano alias claude do ~/.zshrc"
fi
echo
echo "Gotowe. Zamknij całkiem Claude Desktop i Antigravity, otwórz je ponownie i otwórz nowy terminal."
