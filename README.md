# netsplit: telefon domyślnie, router dla wybranych aplikacji

## Co robi (jak wpinka do istniejącego systemu)

| Ruch | Telefon ma internet | Telefon zapchany pobieraniem | Telefonu brak / bez danych | Router bez internetu (SIM) |
|---|---|---|---|---|
| Claude Code, Claude Desktop, Antigravity | **router** (bez limitu, max 20 Mbit) | **router** (więc nie czują korka) | router | telefon |
| Przeglądarka, apt, reszta | **telefon** | telefon | router z limitem 512 kbit/s | telefon |

Elementy i to, za co odpowiadają:

1. **NetworkManager connectivity check** (`90-netsplit-connectivity.conf`): co 30 s sprawdza każde łącze osobno. Łącze bez internetu dostaje karę +20000 do metryki trasy, więc system sam przestaje go używać.
2. **Metryka routera 700** (telefon ma domyślnie 100): w zwykłym wyborze trasy telefon wygrywa.
3. **router.slice** (cgroup, czyli "grupa procesów" w systemd): programy uruchomione przez `via-router` trafiają do tej grupy, razem z procesami potomnymi.
4. **nftables**: pakiety z tej grupy dostają znak (fwmark 0x100), a `ip rule` kieruje je do osobnej tablicy tras, w której jest tylko router. Gdy router traci internet, tablica jest czyszczona i te aplikacje idą przez telefon.
5. **tc (traffic control, HTB + IFB)**: na interfejsie routera wszystko bez znaku ma limit 512 kbit/s pobierania i 256 kbit/s wysyłania.
6. **Usługa `netsplit.service`**: co 5 s pilnuje, żeby to wszystko było na miejscu.

## Instalacja (ok. 3 min)

```sh
cd /ścieżka/do/netsplit
sudo ./install.sh          # sam znajdzie interfejs routera; jak nie, podaj go: sudo ./install.sh enp3s0
./install-user.sh          # bez sudo: slice, via-router, skróty .desktop, alias claude w ~/.zshrc
```

Potem zamknij całkowicie Claude Desktop i Antigravity (także z zasobnika), uruchom je od nowa i otwórz nowy terminal.

Ustawienia (limity) są w `/etc/netsplit.conf`. Po zmianie: `sudo systemctl restart netsplit`.

## Test

```sh
sudo netsplit status                    # przegląd: trasy, tablica 100, router.slice, limity
curl -s ifconfig.me; echo               # IP publiczne telefonu
via-router curl -s ifconfig.me; echo    # IP publiczne routera (MUSI być inne)
```

Limit przeglądarki: wyłącz tethering na telefonie i odczekaj ok. 10 s, potem:

```sh
curl -o /dev/null -w '%{speed_download}\n' https://proof.ovh.net/files/10Mb.dat              # ~64000 (512 kbit/s)
via-router curl -o /dev/null -w '%{speed_download}\n' https://proof.ovh.net/files/10Mb.dat   # dużo więcej
```

Failover: w panelu routera wyłącz dane mobilne. W ciągu ~35 s `via-router curl -s ifconfig.me` pokaże IP telefonu, a `ip route` pokaże router z metryką 20700. Po włączeniu danych wraca samo.

## Cofnięcie

```sh
sudo ./uninstall.sh
```

## Ograniczenia, o których warto wiedzieć

- Limit to prędkość, nie wielkość pliku. Przy 512 kbit/s YouTube w 144p może jeszcze działać; 360p już się tnie. Zmień `DOWN_LIMIT`, jeśli trzeba.
- Przy przełączeniu łącza aplikacje priorytetowe tracą otwarte połączenia i łączą się ponownie (kilka sekund).
- Wszystko, co odpalisz z terminala w Antigravity albo z Claude Code (np. `npm install`), też idzie przez router, do 20 Mbit/s. Jeśli to za dużo dla pakietu SIM, zmniejsz `PRIO_RATE`.
- Te aplikacje nie używają IPv6 (router zwykle go nie ma), więc od razu idą przez IPv4.
- Przeglądarka nie przełącza się na router przy korku na telefonie, tylko gdy telefonu nie ma albo nie ma on internetu.
