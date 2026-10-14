# modules/llm.nix — feature `llm-local`
#
# Ticket 01: ruta canónica de los pesos y `llm-pull`.
#
# Los pesos no viven ni en el store de Nix (17 GB mutables, que el GC se llevaría)
# ni dentro del home (que está en 0700, así que un usuario de sistema no puede
# atravesarlo). Viven en `/var/lib/llm/models`, propiedad del usuario de sistema
# `llm` que este módulo crea, y se verifican contra el `sha256` publicado.
#
# Este corte es el prefactor: el motor acotado a `sm_120`, `llm-serve`,
# `llm-server`, `llm-check` y la elección de la variante activa llegan en los
# tickets siguientes sobre este mismo archivo, en el orden de la cadena del
# feature. La tabla de variantes de abajo es la que `llm-pull` necesita para
# bajar cualquiera de las publicadas.
#
# Vocabulario (docs/agents/domain.md): pesos, cuantización, variante, fit,
# prefill/decode, offload, llm-pull, llm-serve, alias.

{ config, pkgs, lib, ... }:

let

  # ==========================================================================
  # Pesos: dónde viven y cuáles son
  # ==========================================================================

  # Ruta canónica, fuera del home y fuera del store.
  llmDir = "/var/lib/llm";
  modelsDir = "${llmDir}/models";

  # Repositorio publicado, revisión `313e55f61a045dd18ac023d28fe845ee35988a5d`
  # (2026-10-03). La URL usa `resolve/main`, pero el hash es lo que manda: la
  # verificación es contra el `sha256` pinneado, no contra la ruta.
  repoUrl = "https://huggingface.co/SC117/Qwen3.6-35B-A3B-uncensored-heretic-Native-MTP-Preserved-APEX-GGUF";
  baseName = "Qwen3.6-35B-A3B-uncensored-heretic-Native-MTP-Preserved";

  # Tabla pinneada de la familia: variante -> { archivo publicado, bytes, sha256 }.
  # Tamaños y hashes verificados contra `x-linked-size` y `x-linked-etag` del CDN
  # de Hugging Face, y `x-linked-etag` coincide con el `sha256sum` local de la
  # variante `I-Compact` y de su `mmproj`, que son las dos que ya están en disco.
  # Los tres nombres de archivo son los publicados por el repo (no se renombra
  # nada: la copia de los que ya existen es byte por byte, con el mismo nombre).
  variantes = {
    "I-MINI" = {
      archivo = "${baseName}-APEX-I-MINI.gguf";
      bytes = 14273277376;
      sha256 = "e4eae0e289b36039faa26f955ca021025754e0c56130a16746749bb1491118d4";
    };
    "I-Compact" = {
      archivo = "${baseName}-APEX-I-Compact.gguf";
      bytes = 17016624544;
      sha256 = "ff82d1993140be550f21f17ec9e93697a060d71ce15d8f6089c911032b448058";
    };
    "I-Balanced" = {
      archivo = "${baseName}-APEX-I-Balanced.gguf";
      bytes = 25962671520;
      sha256 = "782636c45124fd40bf55254f802aba3b6c14e53d36f7a60f724f332761e9aa89";
    };
    "I-Quality" = {
      archivo = "${baseName}-APEX-I-Quality.gguf";
      bytes = 23514746272;
      sha256 = "31a6a415d4de270cdd2128103a671202f4b92b6eb30c5f87934f3b06fc2a55cc";
    };
    # El `mmproj` no es una variante del modelo: es el proyector de visión que la
    # variante activa usa. Se pinnea igual, para que la migración y la
    # verificación sean la misma operación.
    "mmproj" = {
      archivo = "mmproj-${baseName}-APEX-F16.gguf";
      bytes = 899283072;
      sha256 = "c8e702344a81f8c226a914aa980ed6e1f604bce9374f1fed8e65c896908af414";
    };
  };

  # `case` de bash con la tabla, generado desde `variantes` para que la lista de
  # la que se baja exista una sola vez.
  casosVariantes = lib.concatStringsSep "\n" (
    lib.mapAttrsToList
      (nombre: v: "      ${nombre}|${v.archivo}) archivo=\"${v.archivo}\"; bytes_pin=\"${toString v.bytes}\"; sha_pin=\"${v.sha256}\" ;;")
      variantes
  );

  # ==========================================================================
  # llm-pull
  # ==========================================================================

  # Descarga reanudable contra el hash pinneado. Solo renombra al nombre final
  # si el `sha256` y el tamaño coinciden; si no, informa esperado vs obtenido,
  # conserva el `.part` y falla sin renombrar.
  #
  # Escribe en la ruta canónica, que pertenece a `llm:llm`, así que se corre
  # como root, como `llm`, o por la unidad oneshot (queda en el journal):
  #   systemctl start 'llm-pull@I-Quality.service'
  llm-pull = pkgs.writeShellApplication {
    name = "llm-pull";
    runtimeInputs = [ pkgs.aria2 pkgs.coreutils ];
    text = ''
      set -euo pipefail

      dest="${modelsDir}"
      url_base="${repoUrl}/resolve/main"

      usage() {
        printf '%s\n' \
          "llm-pull — descarga reanudable y verificada de las variantes publicadas (llm-local)" \
          "" \
          "Uso: llm-pull [opciones] <variante>" \
          "" \
          "  <variante>       I-MINI | I-Compact | I-Balanced | I-Quality | mmproj," \
          "                   o el nombre de archivo publicado" \
          "  --dest DIR       directorio canónico (por defecto ${modelsDir})" \
          "  --url URL        origen (por defecto, resolve/main del repo pinneado)" \
          "  --sha256 HASH    hash esperado (por defecto, el pinneado de la variante)" \
          "  --bytes N        tamaño esperado (por defecto, el pinneado)" \
          "  --check          no descarga: verifica el archivo final" \
          "  -h, --help       esto" \
          "" \
          "Sale 0 si el archivo queda verificado; 1 si hay discrepancia de hash o de" \
          "tamaño; 2 si el uso es incorrecto; 3 si la descarga queda incompleta;" \
          "4 si --check no encuentra el archivo. El .part nunca se borra: la próxima" \
          "corrida reanuda desde ahí."
      }

      solo_check="no"
      nombre=""
      url=""
      sha_esperado=""
      bytes_esperado=""

      while [ "$#" -gt 0 ]; do
        case "$1" in
          --dest)
            [ "$#" -ge 2 ] || { echo "llm-pull: --dest necesita un valor" >&2; exit 2; }
            dest="$2"; shift 2 ;;
          --url)
            [ "$#" -ge 2 ] || { echo "llm-pull: --url necesita un valor" >&2; exit 2; }
            url="$2"; shift 2 ;;
          --sha256)
            [ "$#" -ge 2 ] || { echo "llm-pull: --sha256 necesita un valor" >&2; exit 2; }
            sha_esperado="$2"; shift 2 ;;
          --bytes)
            [ "$#" -ge 2 ] || { echo "llm-pull: --bytes necesita un valor" >&2; exit 2; }
            bytes_esperado="$2"; shift 2 ;;
          --check)
            solo_check="si"; shift ;;
          -h|--help)
            usage; exit 0 ;;
          --)
            shift; break ;;
          -*)
            echo "llm-pull: opción desconocida: $1" >&2; usage >&2; exit 2 ;;
          *)
            [ -z "$nombre" ] || { echo "llm-pull: sobra un argumento: $1" >&2; exit 2; }
            nombre="$1"; shift ;;
        esac
      done

      [ -n "$nombre" ] || { echo "llm-pull: falta la variante" >&2; usage >&2; exit 2; }

      # Tabla pinneada: variante (o nombre de archivo) -> archivo, bytes, sha256.
      archivo=""
      bytes_pin=""
      sha_pin=""
      case "$nombre" in
      ${casosVariantes}
      *) archivo="$nombre" ;;
      esac

      [ -n "$url" ] || url="$url_base/$archivo"
      [ -n "$sha_esperado" ] || sha_esperado="$sha_pin"
      [ -n "$bytes_esperado" ] || bytes_esperado="$bytes_pin"
      if [ -z "$sha_esperado" ] || [ -z "$bytes_esperado" ]; then
        echo "llm-pull: $nombre no está en la tabla pinneada; hay que dar --sha256 y --bytes" >&2
        exit 2
      fi

      destino="$dest/$archivo"
      parte="$destino.part"

      verifica() {
        # verifica <ruta>: imprime esperado vs obtenido y sale 0 si coincide.
        local ruta="$1" tam sum
        tam=$(stat -c %s "$ruta")
        sum=$(sha256sum "$ruta" | cut -d' ' -f1)
        echo "llm-pull: archivo $ruta"
        echo "llm-pull: tamaño esperado $bytes_esperado B, obtenido $tam B"
        echo "llm-pull: sha256 esperado $sha_esperado"
        echo "llm-pull: sha256 obtenido $sum"
        if [ "$tam" = "$bytes_esperado" ] && [ "$sum" = "$sha_esperado" ]; then
          return 0
        fi
        return 1
      }

      # --- solo verificación ------------------------------------------------
      if [ "$solo_check" = "si" ]; then
        if [ ! -f "$destino" ]; then
          echo "llm-pull: falta $destino" >&2
          echo "llm-pull: esperaba $archivo, $bytes_esperado B, sha256 $sha_esperado" >&2
          exit 4
        fi
        if verifica "$destino"; then
          echo "llm-pull: OK"
          exit 0
        fi
        echo "llm-pull: DISCREPANCIA: $destino no corresponde al pin" >&2
        exit 1
      fi

      # --- descarga ---------------------------------------------------------
      if [ -f "$destino" ]; then
        if verifica "$destino"; then
          echo "llm-pull: ya presente y verificado; no se baja ningún byte"
          exit 0
        fi
        echo "llm-pull: $destino existe pero no corresponde al pin; no se sobrescribe" >&2
        exit 1
      fi

      mkdir -p "$dest"

      # Un `.part` completo (una corrida anterior murió entre la descarga y la
      # verificación) se verifica sin volver a bajar nada.
      if [ -f "$parte" ] && [ "$(stat -c %s "$parte")" = "$bytes_esperado" ]; then
        echo "llm-pull: el .part ya tiene los $bytes_esperado B; no se baja nada y se verifica"
      else
        if [ -f "$parte" ]; then
          echo "llm-pull: reanudando desde $parte ($(stat -c %s "$parte") B ya presentes)"
        else
          echo "llm-pull: bajando $archivo ($bytes_esperado B) de $url"
        fi

        if ! aria2c --continue=true --auto-file-renaming=false --allow-overwrite=true \
              --file-allocation=none --split=4 --max-connection-per-server=4 \
              --min-split-size=1M --summary-interval=30 \
              --dir="$dest" --out="$archivo.part" "$url"; then
          echo "llm-pull: descarga incompleta; el .part queda para reanudar: $parte" >&2
          exit 3
        fi
      fi

      if verifica "$parte"; then
        mv -f "$parte" "$destino"
        echo "llm-pull: hash verificado; renombrado a $destino"
        exit 0
      fi

      echo "llm-pull: DISCREPANCIA: no se renombra nada y el .part queda en $parte" >&2
      exit 1
    '';
  };

in
{
  # ==========================================================================
  # El usuario de servicio dueño de la ruta canónica
  # ==========================================================================

  users.groups.llm = { };

  users.users.llm = {
    isSystemUser = true;
    group = "llm";
    home = llmDir;
    description = "Dueño de los pesos de llm-local en ${modelsDir}";
  };

  # ==========================================================================
  # La ruta canónica
  # ==========================================================================

  systemd.tmpfiles.rules = [
    "d ${llmDir} 0750 llm llm -"
    "d ${modelsDir} 0750 llm llm -"
  ];

  # ==========================================================================
  # llm-pull
  # ==========================================================================

  environment.systemPackages = [ llm-pull ];

  # La misma descarga, con registro en el journal:
  #   systemctl start 'llm-pull@I-Quality.service'
  systemd.services."llm-pull@" = {
    description = "Descarga y verifica la variante %i de los pesos (llm-local)";
    serviceConfig = {
      Type = "oneshot";
      User = "llm";
      Group = "llm";
      ExecStart = "${llm-pull}/bin/llm-pull %i";
    };
  };
}
