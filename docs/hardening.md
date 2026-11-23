# Endurecimiento del sistema (ticket 09)

Qué se aplicó, qué se decidió no hacer y con qué evidencia. La regla del repo: un cambio entra
cuando hay forma de comprobarlo, o se justifica por qué no la hay.

## Aplicado

### llm-server en sandbox

`modules/llm.nix`: `ProtectSystem = "strict"`, `ProtectHome`, `PrivateTmp`, `NoNewPrivileges`,
`RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ]`, `ProtectKernelTunables`,
`ProtectKernelModules`, `ProtectControlGroups` y `CapabilityBoundingSet = ""`.

El servicio solo lee los pesos de `/var/lib/llm` y escucha en loopback: no escribe nada ni necesita
privilegios. **Sin verificar sirviendo**: `/var/lib/llm/models` está vacío, así que `llm-pull` corta
en `ExecStartPre` y no hay forma de ejercitar la ruta CUDA + HTTP. La comprobación real queda para
cuando se traigan pesos.

### rp_filter

`modules/boot.nix`: `net.ipv4.conf.all.rp_filter = 2` y `net.ipv4.conf.default.rp_filter = 2`.

Antes `all` valía 0 mientras el default por interfaz ya era 2: la política efectiva dependía de por
qué interfaz entrara el paquete. Se elige *loose* (2) y no *strict* (1) porque con `tailscale0` y
`wlan0` a la vez hay rutas asimétricas, y strict tiraría el camino del tailnet que sí se usa.

### Bluetooth

`hardware.bluetooth.powerOnBoot = false`. En la sesión diaria el controlador medía `Powered: no`;
apagarlo al arrancar evita levantar un daemon y un adaptador que no se usan. Revertirlo es volver a
`true`.

### Wake-on-LAN

Eliminado: regla udev, unidad `wol-enp3s0` y el paquete `ethtool`. Exigía Ethernet permanente (este
portátil vive en Wi-Fi) y mantenía el PHY encendido con batería.

## Decidido no hacer, y por qué

### AppArmor: no

Necesita entrar en `lsm=` (hoy `landlock,yama,bpf`) y un reinicio; encima no hay perfiles útiles
para el stack real (NVIDIA propietario, Steam/Wine, Wayland) y todos los servicios de esta máquina
son locales o de loopback. El coste se pagaría en un arranque frágil y el beneficio es dudoso. Se
revisa si algún día se expone un servicio de red de verdad.

### Kernel lockdown: no

`integrity` bloquea cargar el módulo de NVIDIA (sin firmar) y `kexec`; `confidentiality` no aporta
gran cosa mientras el disco no esté cifrado (ticket 06). Revisar **después** del 06, que es cuando
el lockdown empieza a tener algo que proteger.

### DNS sin cifrar: decisión consciente

`1.1.1.1` y `8.8.8.8` en claro. El resolver no ve las consultas del ISP, pero la red local sí.
Alternativa pendiente de valorar: un resolver propio (`unbound`/`dnscrypt`) en loopback.

### MAC randomization: apagada a propósito

`wifi.scan-rand-mac-address = false` porque las redes que se usan son conocidas y hay filtrado por
MAC en casa. Sin redes públicas habituales no compensa el coste de re-asociación.

### SearXNG: sin límites porque no está expuesto

Escucha solo en `127.0.0.1:8888`. Si algún día se publica, van rate limits y autenticación antes.

## Pendiente

- Probar `llm-server` con pesos reales (sandbox incluido).
- Revisar lockdown y DNS cifrado cuando el ticket 06 esté hecho.
