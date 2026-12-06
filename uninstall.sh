#!/bin/bash
# Cofa wszystko. Uruchom: sudo ./uninstall.sh
set -u
[ "$(id -u)" -eq 0 ] || { echo "Uruchom przez sudo."; exit 1; }
. /etc/netsplit.conf 2>/dev/null
systemctl disable --now netsplit.service
rm -f /etc/systemd/system/netsplit.service /usr/local/sbin/netsplit \
      /etc/NetworkManager/conf.d/90-netsplit-connectivity.conf /etc/netsplit.conf
systemctl daemon-reload
if [ -n "${ROUTER_IF:-}" ]; then
    CON=$(nmcli -g GENERAL.CONNECTION device show "$ROUTER_IF")
    nmcli connection modify "$CON" ipv4.route-metric -1 ipv6.route-metric -1
    nmcli connection up "$CON" >/dev/null
fi
systemctl reload NetworkManager
U=${SUDO_USER:-${PRIO_USER:-}}; [ -n "$U" ] || { echo "Nie znam użytkownika: uruchom przez sudo."; exit 1; }; H=$(getent passwd "$U" | cut -d: -f6)
sudo -u "$U" XDG_RUNTIME_DIR="/run/user/$(id -u "$U")" systemctl --user disable --now router-keepalive.service
rm -f "$H/.config/systemd/user/router.slice" "$H/.config/systemd/user/router-keepalive.service" "$H/.local/bin/via-router"
grep -l 'via-router' "$H"/.local/share/applications/*.desktop 2>/dev/null | xargs -r sed -i -E "s|^Exec=$H/.local/bin/via-router |Exec=|"
sed -i '/# netsplit/,+1d' "$H/.zshrc"
echo "Usunięto. (Skróty .desktop w ~/.local/share/applications zostały odkręcone, możesz je skasować.)"
