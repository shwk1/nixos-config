{ config, lib, pkgs, ... }:

# SSH para el iPhone (Atajos de iOS) sobre Tailscale.
# Modelo: usuario dedicado `phone` (sin wheel, sin shell útil), una clave con
# `command=` forzado y `restrict`, y un despachador con lista blanca fija:
# el cliente solo elige un *nombre*, nunca argumentos ni shell.
# Deshabilitado por defecto: no hay sshd hasta poner `enable = true` y una clave.
let
  cfg = config.phoneSsh;

  # Un script por acción; el nombre es lo único que el iPhone puede pedir.
  actionScripts = lib.mapAttrs
    (name: body: pkgs.writeShellScript "phone-action-${name}" body)
    cfg.actions;

  dispatcher = pkgs.writeShellScript "phone-dispatch" ''
    set -eu
    req="''${SSH_ORIGINAL_COMMAND:-}"
    case "$req" in
      ${lib.concatStringsSep "\n      " (lib.mapAttrsToList
        (name: script: "${lib.escapeShellArg name}) exec ${script} ;;") actionScripts)}
      "") echo "acciones: ${lib.concatStringsSep " " (lib.attrNames cfg.actions)}" ;;
      *) echo "accion no permitida" >&2; exit 126 ;;
    esac
  '';
in
{
  options.phoneSsh = {
    enable = lib.mkEnableOption "SSH restringido para el iPhone vía Tailscale";

    publicKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "ssh-ed25519 AAAA... iphone-atajos" ];
      description = "Claves públicas (solo la pública) de la clave dedicada del iPhone.";
    };

    actions = lib.mkOption {
      type = lib.types.attrsOf lib.types.lines;
      default = {
        estado = ''
          uptime
          df -h / /mnt/data 2>/dev/null
          free -h | head -2
        '';
      };
      description = "Nombre -> script. Sin parámetros del cliente; añadir una acción = una entrada.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = cfg.publicKeys != [ ];
      message = "phoneSsh.enable requiere al menos una clave en phoneSsh.publicKeys.";
    }
    {
      # Nombres literales: sin comodines de `case` ni metacaracteres de shell.
      assertion = lib.all (n: builtins.match "[a-z0-9_-]+" n != null) (lib.attrNames cfg.actions);
      message = "phoneSsh.actions: los nombres solo admiten [a-z0-9_-].";
    }];

    users.users.phone = {
      isSystemUser = true;
      group = "phone";
      home = "/var/empty";
      shell = "${pkgs.bash}/bin/bash"; # sshd lo necesita para ejecutar el command= forzado
      # PATH fijo para los scripts; sin sudo ni grupos extra.
      openssh.authorizedKeys.keys = map
        (k: ''command="${dispatcher}",restrict,from="100.64.0.0/10" ${k}'')
        cfg.publicKeys;
    };
    users.groups.phone = { };

    services.openssh = {
      enable = true;
      openFirewall = false; # solo tailscale0, ver abajo
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AllowUsers = [ "phone" ];
        MaxAuthTries = 3;
      };
    };

    # Mismo patrón que 3081/8787: escucha en 0.0.0.0 pero solo se abre en tailscale0
    # (evita la carrera de bind a la IP antes de que exista la interfaz).
    networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 22 ];
  };
}
