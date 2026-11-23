# Puertos, binds y firewall

Auditoría del 2026-11-23 (`ss -tlnp` / `ss -ulnp` con el sistema en marcha). Regla que
gobierna la tabla: **un puerto escucha donde su dueño lo necesita, el firewall abre solo
lo que otro dispositivo tiene que alcanzar, y eso se decide por escrito.**

## Inventario

| Puerto | Proto | Dueño | Bind | Auth | Quién debe llegar |
| --- | --- | --- | --- | --- | --- |
| 3080 | TCP | DSH web (`node`, perfil `autoupgrade`) | `127.0.0.1` | cookie de sesión (401 sin ella) | solo local |
| 3081 | TCP | dsh-pocket (dentro del host DSH) | `0.0.0.0` | PIN (`lanAuthEnabled`) + token por LAN | teléfono, por tailnet |
| 8787 | TCP | dsh-peer-notify | `0.0.0.0` | token de emparejamiento de un solo uso | otro nodo del tailnet |
| 8080 | TCP | `llm-server` (llama.cpp, on demand) | `127.0.0.1` | ninguna | solo local |
| 18787 | TCP | billion-context | `127.0.0.1` | ninguna | solo local |
| 6446 | TCP | oc-gateway (`systemd --user`) | `127.0.0.1` | clave API en `key.env` | solo local |
| 8888 | TCP | SearXNG | `127.0.0.1` | ninguna | solo local |
| 631 | TCP | cupsd | `127.0.0.1`, `::1` | ninguna | solo local |
| 1716 | UDP | KDE Connect | `0.0.0.0` | certificado de emparejamiento | LAN (hoy bloqueado) |
| 5353 | UDP | mDNS (Avahi/KDE Connect) | `0.0.0.0` | ninguna | LAN |
| 27015 | TCP | Steam, servidor dedicado | `0.0.0.0` | ninguna | LAN (invitados) |
| 27036/27037 | TCP | Steam Remote Play | `0.0.0.0` | PIN de Remote Play | LAN |
| 27036 | UDP | Steam Remote Play | `0.0.0.0` | PIN de Remote Play | LAN |
| 41641 | UDP | tailscaled (WireGuard) | `0.0.0.0` | clave del nodo | internet / tailnet |
| efímeros | TCP | `agy`, `steam`, `antigravity-ide` | `127.0.0.1` | ninguna | solo local |

`agy` (puente de Antigravity) y el language server del IDE abren puertos efímeros en
loopback: no necesitan firewall.

## Firewall: antes → después

| Puerto | Antes | Ahora |
| --- | --- | --- |
| 3080 | `allowedTCPPorts` global | sin agujero (vive en loopback) |
| 8080 | `allowedTCPPorts` global | sin agujero (vive en loopback) |
| 3081 | `allowedTCPPorts` global (LAN + tailnet) | solo `tailscale0` |
| 8787 | cerrado también en tailnet (inalcanzable) | solo `tailscale0` |
| 27015/27036/27037 TCP, 27031-27036 UDP | abiertos por `programs.steam` | igual (los abre `modules/games.nix`) |

Decisiones:

- **3081 y 8787 solo por tailnet.** Los dos bindean `0.0.0.0` por diseño del plugin; el
  firewall es la capa que corta la LAN. El teléfono entra con Tailscale instalado, no por
  Wi-Fi directa. Si algún día quieres el teléfono por LAN, se añade
  `interfaces."wlan0".allowedTCPPorts` y se asume el riesgo del PIN.
- **Steam no se tocó.** `remotePlay.openFirewall` y `dedicatedServer.openFirewall` están
  puestos en `modules/games.nix` (defaults de nixpkgs); son agujeros con dueño y sin auth
  fuerte. Si no usas Remote Play ni servidores dedicados, apágalos ahí y el firewall
  cierra 27015/27036/27037 solo.
- **Quién corta de verdad en el tailnet es Tailscale, no esta regla.** `ts-input` acepta todo lo
  que entra por `tailscale0` antes de que nixos-fw lo mire (contador de la regla en 0 con el
  teléfono respondiendo 200; 187 paquetes en la cadena de Tailscale). La regla de 3081/8787
  documenta la intención y sirve el día que se cambie el modelo de confianza; lo que cierra la
  LAN es la ausencia de regla para `wlan0` y la política por defecto en `drop`.
- **KDE Connect no funciona por LAN hoy**: el módulo abre UDP 1714-1764, pero la lista
  efectiva de `allowedUDPPorts` no lo incluye, así que el descubrimiento se pierde. Queda
  fuera de este ticket; si lo quieres, es una línea en el host.

## Verificación (tras `nh os switch`)

Desde el propio portátil:

```bash
ss -tlnp | grep -E ':(3080|3081|8080|8787)\b'
sudo nft list ruleset | grep -n 'nixos-fw'
```

Desde el teléfono con Tailscale (debe responder):

```bash
curl -sS -m 5 -o /dev/null -w 'pocket %{http_code}\n' http://100.124.163.48:3081/
curl -sS -m 5 http://100.124.163.48:8787/       # 404 JSON = peer-notify vivo
```

Desde otro equipo de la LAN (debe fallar: timeout, no "connection refused"):

```bash
nc -zvw3 192.168.1.140 3081
nc -zvw3 192.168.1.140 8787
curl -m 5 http://192.168.1.140:3080/
```

Un fallo por timeout es lo esperado (el firewall descarta); "connection refused" sería que
el servicio no escucha, no que el firewall esté cerrando.
