#!/bin/bash
# Część systemowa. Uruchom: sudo ./install.sh [interfejs_routera]
set -euo pipefail
cd "$(dirname "$0")"
[ "$(id -u)" -eq 0 ] || { echo "Uruchom przez sudo."; exit 1; }

TETHER_DRIVERS='rndis_host|cdc_ncm|cdc_ether|ipheth'
ROUTER_IF="${1:-}"
if [ -z "$ROUTER_IF" ]; then
    cands=()
    while IFS=: read -r dev type state; do
        [ "$type" = ethernet ] || continue
        [[ "$state" == connected* ]] || continue
        drv=$(basename "$(readlink -f "/sys/class/net/$dev/device/driver" 2>/dev/null)" 2>/dev/null || true)
        [[ "$drv" =~ ^($TETHER_DRIVERS)$ ]] && continue
        cands+=("$dev")
    done < <(nmcli -t -f DEVICE,TYPE,STATE device)
    if [ "${#cands[@]}" -ne 1 ]; then
        echo "Nie umiem jednoznacznie wskazać interfejsu routera (znalezione: ${cands[*]:-brak})."
        echo "Podaj go ręcznie, np.: sudo ./install.sh enp3s0"
        nmcli -f DEVICE,TYPE,STATE,CONNECTION device
        exit 1
    fi
    ROUTER_IF=${cands[0]}
fi
PRIO_USER="${SUDO_USER:-$(logname 2>/dev/null || true)}"
[ -n "$PRIO_USER" ] || { echo "Nie wiem, dla którego użytkownika instalować. Uruchom przez sudo z konta użytkownika."; exit 1; }
echo "Router: $ROUTER_IF   użytkownik: $PRIO_USER"

if [ ! -f /etc/netsplit.conf ]; then
cat > /etc/netsplit.conf <<CONF
# Interfejs, do którego podłączony jest router SIM
ROUTER_IF=$ROUTER_IF
# Użytkownik, którego aplikacje mogą iść przez router
PRIO_USER=$PRIO_USER
# Limit dla zwykłego ruchu (przeglądarka itd.), gdy idzie przez router
DOWN_LIMIT=512kbit
UP_LIMIT=256kbit
# Limit dla aplikacji priorytetowych (Claude, Antigravity) na routerze
PRIO_RATE=20mbit
CONF
fi

install -m 755 netsplit /usr/local/sbin/netsplit
install -m 644 netsplit.service /etc/systemd/system/netsplit.service
install -m 644 90-netsplit-connectivity.conf /etc/NetworkManager/conf.d/90-netsplit-connectivity.conf

# Router gorszy od telefonu w zwykłym wyborze trasy (telefon dostaje domyślne 100)
CON=$(nmcli -g GENERAL.CONNECTION device show "$ROUTER_IF")
echo "Połączenie routera: $CON -> metryka 700"
nmcli connection modify "$CON" ipv4.route-metric 700 ipv6.route-metric 700
systemctl reload NetworkManager
nmcli connection up "$CON" >/dev/null

systemctl daemon-reload
systemctl enable --now netsplit.service
echo
echo "Gotowe. Teraz BEZ sudo: ./install-user.sh"
