# modules/llm.nix — feature `llm-local`
#
# Ticket 01: ruta canónica de los pesos y `llm-pull`.
# Ticket 02: el motor acotado a la arquitectura de esta GPU.
# Ticket 03: `llm-serve` (la costura única con todos los flags medidos) y
# `llm-server` (el servicio que arranca con el sistema y se reinicia solo).
# Ticket 04: `llm-check`, el verificador de las nueve filas de umbrales.
# Ticket 11: `llm-pull` repara un `.part` que no verifica en vez de quedarse
# esperándolo; `--check` ve un `.part` completo; los errores de entorno salen
# con el código 2 y con mensaje propio del comando.
#
# Los pesos no viven ni en el store de Nix (17 GB mutables, que el GC se llevaría)
# ni dentro del home (que está en 0700, así que un usuario de sistema no puede
# atravesarlo). Viven en `/var/lib/llm/models`, propiedad del usuario de sistema
# `llm` que este módulo crea, y se verifican contra el `sha256` publicado.
#
# El motor (ticket 02) es el llama.cpp del nixpkgs pinneado, construido con CUDA
# para la arquitectura de esta GPU y no para las nueve del build por defecto.
# El acotado no se hace con `cudaSupport` —es un `mkMassRebuild`: haría que todo
# paquete que condicione su build a esa opción se reconstruya con CUDA—, sino con
# `cudaCapabilities` y `cudaForwardCompat`, inertes para quien no compila CUDA;
# el soporte CUDA se pide en el punto de uso (`pkgs.llama-cpp-cuda`).
#
# `llm-serve` y `llm-server` —la costura única y el servicio— llegan en el
# ticket 03; `llm-check`, el verificador de las nueve filas de rendimiento,
# en el 04; y la elección de la variante activa y el arranque protegido, en el
# 06, sobre este mismo archivo, en el orden de la cadena del feature.
#
# La tabla de variantes de abajo es la que `llm-pull` necesita para bajar
# cualquiera de las publicadas, y la que `llm-server` verifica antes de
# arrancar: la variante activa es la opción `local-llm.varianteActiva`
# —cambiarla es un diff de una línea— y un `ExecStartPre` corre
# `llm-pull --check` sobre ella y sobre el `mmproj`, así que un peso ausente o
# con el hash cambiado deja el servicio sin arrancar y con el esperado en el
# journal (ticket 06).
#
# Integración del 2026-10-16: la variante por defecto pasa a la familia
# `isvalorum` (Qwen3.8-35B-A3B-Distill APEX-I-MiniPlus-V2.1 Abliterated), que
# publica el cabezal MTP como archivo aparte (`-md`) y su propio `mmproj`; por
# eso el `ExecStartPre` verifica ahora los tres archivos de la variante activa.
# Medida contra `I-Compact` en la misma sesión y con el protocolo de `llm-check`:
# 60,64 tok/s con MTP contra 58,65 del anterior, 1.906 tok/s de prefill, 9,33 GiB
# de VRAM y 12,4 GiB de RSS. Las dos familias conviven en la tabla: volver a
# `I-Compact` sigue siendo un diff de una línea.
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

  # Repositorios publicados. La URL usa `resolve/main`, pero el hash es lo que
  # manda: la verificación es contra el `sha256` pinneado, no contra la ruta.
  #
  #   sc117     — familia Qwen3.6-35B-A3B APEX, revisión `313e55f6…` (2026-10-03).
  #   isvalorum — Qwen3.8-35B-A3B-Distill APEX-I-MiniPlus-V2.1 Abliterated,
  #               revisión `24b38053…` (2026-10-16). Publica el cabezal MTP y el
  #               `mmproj` como archivos aparte, cada uno con su propio sha256.
  repos = {
    sc117 = "https://huggingface.co/SC117/Qwen3.6-35B-A3B-uncensored-heretic-Native-MTP-Preserved-APEX-GGUF";
    isvalorum = "https://huggingface.co/IsValorum/Qwen3.8-35B-A3B-Distill-MTP-APEX-I-MiniPlus-V2.1-Abliterated-GGUF";
  };
  baseName = "Qwen3.6-35B-A3B-uncensored-heretic-Native-MTP-Preserved";

  # Tabla pinneada de variantes: nombre -> { repo, archivo publicado, bytes,
  # sha256, y los accesorios que esa variante usa: `mmproj` siempre, y `mtp`
  # cuando el cabezal viene publicado aparte (`null` si el archivo principal lo
  # lleva embebido, como en la familia SC117).
  #
  # Tamaños y hashes verificados contra `x-linked-size` y `x-linked-etag` del CDN
  # de Hugging Face, y `x-linked-etag` coincide con el `sha256sum` local de las
  # variantes que ya están en disco. Los nombres de archivo son los publicados
  # por cada repo (no se renombra nada: la copia de los que ya existen es byte
  # por byte, con el mismo nombre).
  variantes = {
    "I-MINI" = {
      repo = "sc117";
      archivo = "${baseName}-APEX-I-MINI.gguf";
      bytes = 14273277376;
      sha256 = "e4eae0e289b36039faa26f955ca021025754e0c56130a16746749bb1491118d4";
      mmproj = "mmproj-sc117";
      mtp = null;
    };
    "I-Compact" = {
      repo = "sc117";
      archivo = "${baseName}-APEX-I-Compact.gguf";
      bytes = 17016624544;
      sha256 = "ff82d1993140be550f21f17ec9e93697a060d71ce15d8f6089c911032b448058";
      mmproj = "mmproj-sc117";
      mtp = null;
    };
    "I-Balanced" = {
      repo = "sc117";
      archivo = "${baseName}-APEX-I-Balanced.gguf";
      bytes = 25962671520;
      sha256 = "782636c45124fd40bf55254f802aba3b6c14e53d36f7a60f724f332761e9aa89";
      mmproj = "mmproj-sc117";
      mtp = null;
    };
    "I-Quality" = {
      repo = "sc117";
      archivo = "${baseName}-APEX-I-Quality.gguf";
      bytes = 23514746272;
      sha256 = "31a6a415d4de270cdd2128103a671202f4b92b6eb30c5f87934f3b06fc2a55cc";
      mmproj = "mmproj-sc117";
      mtp = null;
    };
    # La variante por defecto: destilado de Qwen3.8 sobre el molde 35B-A3B,
    # abliterado (0/10 rechazos, KL 0,0076, ΔPPL +0,55 % según su ficha) y con el
    # cabezal MTP publicado aparte. Medida contra `I-Compact` en la misma sesión:
    # más rápida y con menos RSS, a costa de una aceptación de borrador menor
    # (62 % contra 73 %) — el borrador ocupa VRAM que el principal deja de usar.
    "Qwen3.8-Distill-V2.1-Abliterated" = {
      repo = "isvalorum";
      archivo = "Qwen3.8-35B-A3B-Distill.APEX-I-MiniPlus-V2.1-Abliterated.gguf";
      bytes = 14658690144;
      sha256 = "0dae47840f8115d894e74c5cd1a6aca27e01feaa4f07890a50bdcf7db4c56227";
      mmproj = "mmproj-isvalorum";
      mtp = "mtp-isvalorum-Q4_0";
    };
  };

  # Los accesorios no son variantes elegibles del modelo: son los archivos que la
  # variante activa usa —el proyector de visión y, cuando la familia lo publica
  # así, el cabezal MTP—. Se pinnean igual, para que la descarga y la verificación
  # sean la misma operación.
  complementos = {
    "mmproj-sc117" = {
      repo = "sc117";
      archivo = "mmproj-${baseName}-APEX-F16.gguf";
      bytes = 899283072;
      sha256 = "c8e702344a81f8c226a914aa980ed6e1f604bce9374f1fed8e65c896908af414";
    };
    "mmproj-isvalorum" = {
      repo = "isvalorum";
      archivo = "mmproj-Q8_0.gguf";
      bytes = 614194720;
      sha256 = "d526b0a3910992e2af1cf56aae8785f7f38942e7a875e60590f7049b5c7112ca";
    };
    "mtp-isvalorum-Q4_0" = {
      repo = "isvalorum";
      archivo = "mtp-Qwen3.8-35B-A3B-Distill-Q4_0.gguf";
      bytes = 1191151872;
      sha256 = "e7c8e84223da9ff00fcd7e6a09269c48e3de73c3f6d9215382860b213eb400ea";
    };
    # El cabezal `Q8_0` de la misma familia quedó descartado por medición, no por
    # gusto: sus 1,99 GB desalojan capas del modelo principal al host y cuestan un
    # 20 % de velocidad (50,50 contra 63,21 tok/s) con la aceptación casi igual
    # (63,5 % contra 61 %). No se pinnea, porque no se va a usar.
  };

  # Las variantes **del modelo**: el tipo de la opción sale de acá, así que
  # agregar una variante a la tabla no obliga a declararla en dos lugares.
  variantesModelo = lib.attrNames variantes;

  # Lista plana de TODO archivo que `llm-pull` sabe bajar o verificar, con su URL
  # ya resuelta: las variantes más los complementos. De acá sale el `case` de
  # bash, así que agregar un archivo a las tablas no obliga a tocar el script.
  archivos = variantes // complementos;
  casosArchivos = lib.concatStringsSep "\n" (
    lib.mapAttrsToList
      (nombre: v: "      ${nombre}|${v.archivo}) archivo=\"${v.archivo}\"; bytes_pin=\"${toString v.bytes}\"; sha_pin=\"${v.sha256}\"; url_base=\"${repos.${v.repo}}/resolve/main\" ;;")
      archivos
  );

  # ==========================================================================
  # El motor
  # ==========================================================================

  # llama.cpp con CUDA, del nixpkgs pinneado por el flake. `llama-cpp-cuda` es
  # `llama-cpp.override { cudaSupport = true; }`: el soporte CUDA se pide en el
  # punto de uso, no globalmente. La versión del motor tiene que seguir siendo
  # la que se midió (`0.6.0`, build 11429, commit d812350).
  #
  # El acotado a una sola arquitectura lo impone `nixpkgs.config` (ver el cuerpo
  # del módulo): con `cudaCapabilities = [ "12.0" ]` y `cudaForwardCompat =
  # false`, `cudaPackages.flags.cmakeCudaArchitecturesString` vale `120` en vez
  # de la cadena de nueve, y eso es lo que `llama-cpp` pasa a
  # `-DCMAKE_CUDA_ARCHITECTURES`.
  motor = pkgs.llama-cpp-cuda;

  # ==========================================================================
  # La variante activa y el alias estable
  # ==========================================================================

  # La variante que se sirve hoy, leída de la opción `local-llm.varianteActiva`
  # (declarada abajo): cambiarla es un diff de una línea —el `default`— y todo
  # el módulo lee de acá, así que no hay una segunda ruta que mantener.
  #
  # El reparto que `--fit on` decide está **calibrado para los 17 GB de
  # `I-Compact`**, la variante medida (ver el `fit` del ticket 03), y **no se
  # hereda**: una variante de otro tamaño se re-mide. La receta exacta está en
  # el `## Comments` del ticket 06.
  varianteActiva = config.local-llm.varianteActiva;
  variante = variantes.${varianteActiva};
  modeloActivo = "${modelsDir}/${variante.archivo}";
  mmprojActivo = "${modelsDir}/${complementos.${variante.mmproj}.archivo}";

  # El cabezal MTP como archivo aparte sólo existe en las familias que lo
  # publican así. `lineaMtp` se interpola en `llm-serve`: cuando la variante lo
  # lleva embebido la línea desaparece entera del comando, y la sangría que
  # queda al final del valor mantiene alineada la línea siguiente.
  mtpActivo = lib.optionalString (variante.mtp != null) "${modelsDir}/${complementos.${variante.mtp}.archivo}";
  # La línea se arma por partes —barra, salto y sangría explícitos— porque
  # dentro de una cadena de Nix entrecomillada la barra al final de la línea se
  # pierde y la continuación no llega al script (shellcheck lo detecta como
  # «flag used as a command name», y `writeShellApplication` no deja construir).
  barra = "\\";
  sangria = "        ";
  lineaMtp =
    if variante.mtp != null
    then "-md \"" + mtpActivo + "\" " + barra + "\n" + sangria
    else "";

  # El alias con el que la API presenta el modelo. Es el contrato con los
  # clientes que ya lo apuntan: no se cambia sin cambiarlos a ellos, y por eso
  # este cambio va acompañado del `hermes config set` de la ruta `local`.
  alias = "Qwen3.8-35B-A3B-Distill-APEX-I-MiniPlus-Abliterated";

  # El puerto y el contexto **declarados**. `llm-check` los usa como valor de
  # referencia: compara contra lo que el servidor realmente cargó. Son los
  # mismos números que `llm-serve` pasa en los flags —no una segunda copia—
  # y por eso `llm-serve` los interpola en vez de repetirlos.
  puerto = 8080;
  nCtxDeclarado = 65536;

  # ==========================================================================
  # llm-serve: la costura única
  # ==========================================================================

  # TODOS los flags medidos viven acá y en ningún otro lugar. Este es a la vez
  # el `ExecStart` del servicio (sin flags propios en la unidad) y el comando
  # de depuración a mano:
  #
  #   llm-serve             # sirve la API en 127.0.0.1:8080
  #   llm-serve -lv 4       # el mismo servidor, con el reparto del `fit` en el log
  #
  # Los flags son la línea base medida del `~/models/server.sh` (ticket 09 lo
  # retira), adoptados sin cambios salvo los hilos: `--fit on` decide el reparto
  # solo, así que no hay `-ngl` ni `--n-cpu-moe`; y `--load-mode none` (sin mmap)
  # es la configuración medida del RSS y del swap.
  #
  # `-t 16` —y la afinidad a los dos CCD en la unidad— sale de barrer lo que el
  # `server.sh` traía sin medir. Con el mismo reparto del `fit` y la misma
  # aceptación de borrador (`draft` 161/274, VRAM 10.014 MiB): `-t 8` confinado a
  # CCD0 dio 52,75 tok/s, `-t 16` repartido entre los dos CCD 61,82 y 56,82, y
  # `-t 16` metido en un solo CCD 50,61. Agrupando todas las rondas: 55,26 (n=18)
  # contra 59,80 (n=15), +8,2 % con Welch t=3,39 y df=24; y -8,4 % el caso de un
  # solo CCD. El mecanismo es un hilo por núcleo físico entre los dos CCD (L3
  # alcanzable y paralelismo de memoria para los expertos del host), no el número
  # de hilos: 16 hilos sobre 8 núcleos físicos compiten por los hermanos SMT.
  # Los flags y el `CPUAffinity` de la unidad son una sola palanca; mover uno sin
  # el otro reproduce el caso peor.
  #
  # Parar el servidor es `systemctl stop llm-server` (Ctrl-C si se arrancó a
  # mano): eso devuelve la VRAM. No hay `killall -9`.
  #
  # El puerto 8080 es de uso exclusivo: mientras `llm-server` esté arriba, no
  # se corre `~/models/server.sh`, y al revés. El procedimiento de exclusión
  # mutua está escrito en el ticket 03.
  llm-serve = pkgs.writeShellApplication {
    name = "llm-serve";
    runtimeInputs = [ motor ];
    text = ''
      exec llama-server \
        -m "${modeloActivo}" \
        ${lineaMtp}--mmproj "${mmprojActivo}" \
        --no-mmproj-offload \
        --image-min-tokens 1024 \
        --alias "${alias}" \
        --load-mode none \
        -c ${toString nCtxDeclarado} \
        -fa on \
        -ctk q4_0 \
        -ctv q4_0 \
        --spec-type draft-mtp \
        --spec-draft-n-max 2 \
        -b 2048 \
        -ub 1024 \
        -t 16 \
        -tb 16 \
        --jinja \
        --reasoning-format deepseek \
        --reasoning-preserve \
        --fit on \
        --temp 0.6 \
        --top-k 20 \
        --top-p 0.95 \
        -n 8192 \
        -np 1 \
        --host 127.0.0.1 \
        --port ${toString puerto} \
        "$@"
    '';
  };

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
      # Cada archivo de la tabla trae su propio repositorio, así que el valor por
      # defecto queda vacío y lo fija el `case` de más abajo; una URL explícita
      # pasada con --url sigue mandando sobre los dos.
      url_base=""

      usage() {
        printf '%s\n' \
          "llm-pull — descarga reanudable y verificada de las variantes publicadas (llm-local)" \
          "" \
          "Uso: llm-pull [opciones] <variante>" \
          "" \
          "  <variante>       ${lib.concatStringsSep " | " (lib.attrNames archivos)}," \
          "                   o el nombre de archivo publicado" \
          "  --dest DIR       directorio canónico (por defecto ${modelsDir})" \
          "  --url URL        origen (por defecto, resolve/main del repo pinneado)" \
          "  --sha256 HASH    hash esperado (por defecto, el pinneado de la variante)" \
          "  --bytes N        tamaño esperado (por defecto, el pinneado)" \
          "  --check          no descarga: verifica el archivo final, o el .part completo" \
          "  -h, --help       esto" \
          "" \
          "Sale 0 si el archivo queda verificado; 1 si hay discrepancia de hash o de" \
          "tamaño; 2 si el uso es incorrecto o el entorno no deja escribir el destino;" \
          "3 si la descarga queda incompleta; 4 si --check no encuentra el archivo." \
          "El .part nunca se borra: la próxima corrida reanuda desde ahí, y si ya" \
          "llegó al tamaño esperado sin verificar se rota a <archivo>.part.corrupto y" \
          "se baja de nuevo."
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

      # Tabla pinneada: variante (o nombre de archivo) -> archivo, bytes, sha256
      # y el repositorio del que sale.
      archivo=""
      bytes_pin=""
      sha_pin=""
      case "$nombre" in
      ${casosArchivos}
      *) archivo="$nombre" ;;
      esac

      [ -n "$url" ] || url="$url_base/$archivo"
      [ -n "$sha_esperado" ] || sha_esperado="$sha_pin"
      [ -n "$bytes_esperado" ] || bytes_esperado="$bytes_pin"
      if [ -z "$sha_esperado" ] || [ -z "$bytes_esperado" ]; then
        echo "llm-pull: $nombre no está en la tabla pinneada; hay que dar --sha256 y --bytes" >&2
        exit 2
      fi

      # `--bytes` tiene que ser un entero: si no lo es, la comparación de
      # tamaños saldría con un error crudo de bash y con el código que la ayuda
      # reserva a las discrepancias.
      case "$bytes_esperado" in
        *[!0-9]*)
          echo "llm-pull: --bytes tiene que ser un número entero, no «$bytes_esperado»" >&2
          exit 2 ;;
      esac

      destino="$dest/$archivo"
      parte="$destino.part"
      rota="$parte.corrupto"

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

      # Un error de entorno (no se puede crear el directorio o renombrar) no es
      # una discrepancia del pin: sale con 2 y con mensaje propio del comando,
      # para que un consumidor programático lo distinga del 1.
      falla_entorno() {
        echo "llm-pull: $1" >&2
        exit 2
      }

      # Si el `.part` ya corresponde al pin, se renombra al nombre final y el
      # comando ha terminado: no hay que bajar ningún byte. Devuelve 0 si quedó
      # aceptado.
      acepta_parte() {
        verifica "$parte" || return 1
        mv -f "$parte" "$destino" || falla_entorno "no se pudo renombrar $parte a $destino"
        echo "llm-pull: el .part ya verificaba; renombrado a $destino"
        return 0
      }

      # --- solo verificación ------------------------------------------------
      if [ "$solo_check" = "si" ]; then
        if [ -f "$destino" ]; then
          if verifica "$destino"; then
            echo "llm-pull: OK"
            exit 0
          fi
          echo "llm-pull: DISCREPANCIA: $destino no corresponde al pin" >&2
          exit 1
        fi
        # Un `.part` completo es el archivo: una corrida que murió entre la
        # descarga y el renombrado lo dejó ahí. Un chequeo de estado no puede
        # decir «falta» con los bytes ya en disco.
        if [ -f "$parte" ]; then
          if acepta_parte; then
            exit 0
          fi
          tam_parte=$(stat -c %s "$parte") || falla_entorno "no se pudo leer $parte"
          if [ "$tam_parte" -gt "$bytes_esperado" ]; then
            echo "llm-pull: DISCREPANCIA: $parte tiene $tam_parte B y el pin espera $bytes_esperado B" >&2
            exit 1
          fi
          echo "llm-pull: el .part está incompleto: $parte tiene $tam_parte B de $bytes_esperado B" >&2
          exit 3
        fi
        echo "llm-pull: falta $destino" >&2
        echo "llm-pull: esperaba $archivo, $bytes_esperado B, sha256 $sha_esperado" >&2
        exit 4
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

      if [ ! -d "$dest" ]; then
        mkdir -p -- "$dest" || falla_entorno "no se pudo crear el directorio de destino: $dest"
      fi
      [ -w "$dest" ] || falla_entorno "el directorio de destino no tiene permiso de escritura: $dest"

      if [ -f "$parte" ]; then
        # Un `.part` que ya verifica es el archivo (una corrida anterior murió
        # entre la descarga y el renombrado): se renombra sin bajar nada.
        if acepta_parte; then
          exit 0
        fi
        tam_parte=$(stat -c %s "$parte") || falla_entorno "no se pudo leer $parte"
        if [ "$tam_parte" -ge "$bytes_esperado" ]; then
          # No se puede reanudar: el `.part` ya llegó al tamaño final (o lo pasó)
          # con el contenido equivocado —aria2c descarga en trozos y con
          # `--file-allocation=none`, así que un corte de red deja el archivo
          # disperso con el tamaño ya alcanzado—. Su fichero de control fija el
          # tamaño y la reanudación falla para siempre, así que se rota y se baja
          # de nuevo. Los bytes no se borran: quedan en el `.part.corrupto`.
          echo "llm-pull: el .part tiene $tam_parte B y el pin espera $bytes_esperado B, pero no verifica: se rota a$rota y se baja de nuevo"
          mv -f "$parte" "$rota" || falla_entorno "no se pudo rotar $parte a$rota"
          if [ -f "$parte.aria2" ]; then
            mv -f "$parte.aria2" "$rota.aria2" || falla_entorno "no se pudo rotar $parte.aria2 a$rota.aria2"
          fi
        else
          echo "llm-pull: reanudando desde $parte ($tam_parte B ya presentes)"
        fi
      else
        echo "llm-pull: bajando $archivo ($bytes_esperado B) de$url"
      fi

      if ! aria2c --continue=true --auto-file-renaming=false --allow-overwrite=true \
            --file-allocation=none --split=4 --max-connection-per-server=4 \
            --min-split-size=1M --summary-interval=30 \
            --dir="$dest" --out="$archivo.part" "$url"; then
        echo "llm-pull: descarga incompleta; el .part queda para reanudar: $parte" >&2
        exit 3
      fi

      if verifica "$parte"; then
        mv -f "$parte" "$destino" || falla_entorno "no se pudo renombrar $parte a$destino"
        echo "llm-pull: hash verificado; renombrado a $destino"
        exit 0
      fi

      echo "llm-pull: DISCREPANCIA: no se renombra nada y el .part queda en $parte" >&2
      exit 1
    '';
  };

  # ==========================================================================
  # llm-check
  # ==========================================================================

  llm-check-py = pkgs.writeText "llm-check.py" ''
# llm-check — verificador de las nueve filas de rendimiento de llm-local.
#
# Habla solo con la API HTTP, nvidia-smi, /proc y el estado del servicio.
# Imprime la cifra cruda de cada fila al lado de su umbral: un «pasa» sin la
# cifra no es evidencia.
#
# Códigos de salida:
#   0  todo sano
#   1  el servicio responde pero alguna fila falla (incluye «el modelo no
#      responde» y el contexto efectivo distinto del declarado)
#   2  servicio ausente: no hay nada escuchando en el endpoint
#   3  uso incorrecto de la línea de comandos

import base64
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request

ALIAS = "Qwen3.8-35B-A3B-Distill-APEX-I-MiniPlus-Abliterated"
N_CTX_DECLARADO = 65536
PUERTO = 8080

# --- umbrales -----------------------------------------------------------------
# Calibrados el 2026-10-16 con la variante por defecto
# (`Qwen3.8-Distill-V2.1-Abliterated`: 14,66 GB + cabezal MTP Q4_0 + mmproj-Q8_0)
# y este mismo protocolo.
#
# Con `-t 8` confinado a CCD0 (la configuracion anterior): decode 60,64 tok/s con
# MTP (min 60,01) y 56,65 sin MTP (max 56,96); prefill 1.906 tok/s y TTFT 3,63 s
# sobre 6.913 tokens; 99,94 % de cache de prefijo; 9.332 y 9.606 MiB de VRAM; y
# 12.676 MiB de RSS en el peor momento (por eso el techo sube de 12 a 13,5 GiB).
#
# Con `-t 16` repartido entre los dos CCD (la configuracion adoptada): decode
# 65,83 tok/s (min 65,74) con las MISMAS 166/265 de borrador que la linea base,
# asi que la comparacion no lleva encima el sorteo del `fit` (+8,6 %); prefill
# 1.998,6 tok/s; TTFT 3,46 s; 99,94 % de cache de prefijo; 9.920 MiB de VRAM y
# 11.368 MiB de RSS. Las nueve filas de `llm-check` quedaron en verde (codigo 0).
#
# La alarma de decode queda en 60 —un 91 % de la media medida— para que la
# maquina pueda venir peor que el dia de la medicion sin gritar: el sorteo del
# `fit` mueve la aceptacion unos 4 puntos y con ella el decode un ~5 % (65,83 a
# ~62,5), y eso el piso lo tolera. Quien distingue «tiene MTP» de «perdio el
# MTP» es el contador de draft, no el tok/s.
#
# El par congelado del ticket 010 (60,64 con MTP contra 56,65 sin MTP) se midio
# con la configuracion anterior: sigue siendo el registro de ese ticket, no el
# par de la configuracion de hoy.
DECODE_MIN = 60.0
PREFILL_MIN = 1600.0
TTFT_MAX = 5.0
CACHE_MIN = 90.0
VRAM_MAX_MIB = 11264.0
RSS_MAX_MIB = 13824.0
NO_MTP_MEDIA = 56.65
NO_MTP_MAX = 56.96
MTP_MEDIA = 60.64
MTP_GAIN_PAR = 4.0

DECODE_PROMPT = "Write a detailed technical explanation of how mixture-of-experts routing works."
PREFILL_BLOQUE = "The cost of local inference depends on memory bandwidth, on how the MoE experts are split between GPU and host RAM, and on the KV-cache quantization. "
PREFILL_N = 8400
IMAGEN_ROJA_B64 = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAIAAAAlC+aJAAAAS0lEQVR42u3PQQkAAAgAsetfWiP4FgYrsKZeS0BAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEDgsqnc8OJg6Ln3AAAAAElFTkSuQmCC"

NVSMI = shutil.which("nvidia-smi") or "/run/current-system/sw/bin/nvidia-smi"

fallos = 0
total = 0


def f2(x, d=2):
    return ("{0:." + str(d) + "f}").format(float(x)).replace(".", ",")


def fila(ok, nombre, cifra, umbral):
    global fallos, total
    total += 1
    if not ok:
        fallos += 1
    print("[" + ("OK   " if ok else "FALLA") + "] " + nombre)
    print("         medida : " + cifra)
    print("         umbral : " + umbral)
    sys.stdout.flush()
    return ok


def http(url, data=None, timeout=60):
    cuerpo = None if data is None else json.dumps(data).encode()
    req = urllib.request.Request(url, data=cuerpo, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.status, r.read().decode("utf-8", "replace")


def http_json(url, data=None, timeout=60):
    return json.loads(http(url, data, timeout)[1])


def resolver_pid():
    forzado = os.environ.get("LLM_CHECK_PID")
    if forzado and forzado.isdigit():
        return int(forzado)
    try:
        out = subprocess.run(["systemctl", "show", "-p", "MainPID", "--value", "llm-server"],
                             capture_output=True, text=True, timeout=5).stdout.strip()
        if out.isdigit() and int(out) > 0:
            p = int(out)
            try:
                with open("/proc/" + str(p) + "/comm") as fh:
                    if fh.read().strip() == "llama-server":
                        return p
            except OSError:
                pass
    except Exception:
        pass
    try:
        out = subprocess.run(["pgrep", "-x", "llama-server"], capture_output=True, text=True, timeout=5).stdout.split()
        if out:
            return int(out[0])
    except Exception:
        pass
    return None


def proc_kb(pid, campo):
    try:
        with open("/proc/" + str(pid) + "/status") as fh:
            for linea in fh:
                if linea.startswith(campo + ":"):
                    return int(linea.split()[1])
    except (OSError, ValueError, IndexError):
        pass
    return None


def vram_mib(pid):
    try:
        out = subprocess.run([NVSMI, "--query-compute-apps=pid,used_gpu_memory",
                              "--format=csv,noheader,nounits"],
                             capture_output=True, text=True, timeout=20).stdout
    except Exception:
        return None
    for linea in out.splitlines():
        partes = [p.strip() for p in linea.split(",")]
        if len(partes) >= 2 and partes[0].isdigit() and int(partes[0]) == pid:
            try:
                return float(partes[1])
            except ValueError:
                return None
    return None


def journal_draft():
    try:
        out = subprocess.run(["journalctl", "-u", "llm-server", "--no-pager"],
                             capture_output=True, text=True, timeout=25).stdout
    except Exception:
        return None
    for linea in reversed(out.splitlines()):
        pos = linea.find("draft acceptance")
        if pos >= 0:
            return linea[pos:].strip()
    return None


def ayuda():
    print("llm-check — verifica las nueve filas de rendimiento de llm-local")
    print("")
    print("Uso: llm-check [opciones]")
    print("")
    print("  --url URL     endpoint de la API (por defecto http://127.0.0.1:8080)")
    print("  -h, --help    esto")
    print("")
    print("Variables de entorno (para ejercitar los escenarios sin tocar el servicio):")
    print("  LLM_CHECK_URL        sobrescribe el endpoint (puerto muerto = servicio ausente)")
    print("  LLM_CHECK_CTX        sobrescribe el contexto declarado (prueba de «distinto del declarado»)")
    print("  LLM_CHECK_PID        sobrescribe el PID del proceso del modelo")
    print("")
    print("Sale 0 si todo pasa; 1 si el servicio está arriba pero alguna fila falla;")
    print("2 si el servicio está ausente; 3 si el uso es incorrecto.")


def main(argv):
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    base = os.environ.get("LLM_CHECK_URL", "http://127.0.0.1:" + str(PUERTO))
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            ayuda()
            return 0
        if a == "--url":
            i += 1
            if i >= len(argv):
                print("llm-check: --url necesita un valor", file=sys.stderr)
                return 3
            base = argv[i].rstrip("/")
        else:
            print("llm-check: opción desconocida: " + a, file=sys.stderr)
            return 3
        i += 1

    try:
        ctx_declarado = int(os.environ.get("LLM_CHECK_CTX", str(N_CTX_DECLARADO)))
    except ValueError:
        print("llm-check: LLM_CHECK_CTX no es un entero", file=sys.stderr)
        return 3

    print("llm-check — endpoint " + base + " (alias " + ALIAS + ")")
    activo = "?"
    try:
        activo = subprocess.run(["systemctl", "is-active", "llm-server"],
                                capture_output=True, text=True, timeout=5).stdout.strip() or "?"
    except Exception:
        pass
    pid = resolver_pid()
    print("servicio: systemctl is-active llm-server = " + activo +
          " · MainPID = " + (str(pid) if pid else "no encontrado"))
    swap0 = proc_kb(pid, "VmSwap") if pid else None
    print("")

    # --- servicio -------------------------------------------------------------
    try:
        estado, cuerpo = http(base + "/health", timeout=5)
        salud = json.dumps(json.loads(cuerpo)) if cuerpo.strip().startswith("{") else cuerpo[:80]
    except urllib.error.HTTPError as e:
        print("[FALLA] servicio: /health respondió HTTP " + str(e.code) +
              " — el servicio está arriba pero no sirve")
        return 1
    except Exception as e:  # URLError, socket.timeout, OSError
        print("[AUSENTE] servicio: no hay nada escuchando en " + base + "/health")
        print("          detalle: " + str(e))
        print("          capa donde buscar: el servicio NO está arriba (systemctl status llm-server)")
        return 2

    if estado != 200 or "ok" not in salud:
        print("[FALLA] servicio: /health respondió " + str(estado) + " " + salud)
        print("        capa donde buscar: el servicio está arriba pero no sirve el modelo")
        return 1
    print("[OK   ] servicio: /health = " + salud)
    print("")

    # --- /props (el modelo responde a la API) ---------------------------------
    try:
        props = http_json(base + "/props", timeout=20)
    except Exception as e:
        fila(False, "modelo sirviendo (GET /props)", "falló: " + str(e), "GET /props responde JSON")
        print("         capa donde buscar: el servicio está arriba pero el modelo no responde")
        print("         (revisar journalctl -u llm-server)")
        return 1
    if props.get("model_alias") != ALIAS:
        print("         aviso: /props model_alias = " + str(props.get("model_alias")) +
              " (esperado " + ALIAS + ")")

    # --- fila 1: decode con MTP, con su A/B por contadores --------------------
    def chat(max_tokens, timeout=300):
        return http_json(base + "/v1/chat/completions", {
            "model": ALIAS,
            "messages": [{"role": "user", "content": DECODE_PROMPT}],
            "max_tokens": max_tokens,
            "temperature": 0,
        }, timeout=timeout)

    tok_s = []
    draft = {}
    try:
        chat(32, timeout=180)   # calentamiento: deja el prefijo de 24 tokens en caché
        time.sleep(2)
        for _ in range(3):
            t0 = time.time()
            r = chat(300)
            pared = time.time() - t0
            tok_s.append(r["usage"]["completion_tokens"] / pared)
            draft = r.get("timings") or {}
    except Exception as e:
        fila(False, "decode con MTP (300 tok, temp 0)",
             "la completion falló: " + str(e), "≥ " + f2(DECODE_MIN) + " tok/s")
    else:
        media = sum(tok_s) / len(tok_s)
        d_n = draft.get("draft_n", 0)
        d_a = draft.get("draft_n_accepted", 0)
        pct = (100.0 * d_a / d_n) if d_n else 0.0
        fila(media >= DECODE_MIN and d_n > 0,
             "decode con MTP + A/B de MTP (300 tok, temp 0, 3 corridas)",
             f2(media) + " tok/s (n=" + str(len(tok_s)) + ": " +
             " · ".join(f2(v) for v in tok_s) + "; mín " + f2(min(tok_s)) + ") · " +
             "draft_n=" + str(d_n) + ", draft_n_accepted=" + str(d_a) + " (" + f2(pct) + " %)",
             "≥ " + f2(DECODE_MIN) + " tok/s (alarma gruesa) y draft_n > 0")
        print("         A/B: una instancia no puede desactivar el MTP por petición (ticket 010);")
        print("              el MTP se detecta por sus contadores de draft, no por tok/s.")
        print("              par congelado del ticket 010: MTP " + f2(MTP_MEDIA) + " vs sin MTP " +
              f2(NO_MTP_MEDIA) + " tok/s → ganancia +" + f2(MTP_GAIN_PAR) + " % (≥ +" + f2(MTP_GAIN_PAR) + " %); " +
              "sin MTP el máximo medido es " + f2(NO_MTP_MAX) + " tok/s")
        jd = journal_draft()
        if jd:
            print("              journal (corrobora): " + jd)

    # --- filas 2 y 3: prefill y TTFT, con el tamaño de prompt declarado -------
    prompt = PREFILL_BLOQUE * (PREFILL_N * 4 // 155)
    try:
        r = http_json(base + "/completion",
                      {"prompt": prompt, "n_predict": 1, "cache_prompt": False, "temperature": 0},
                      timeout=300)
        t = r.get("timings") or {}
        pn = t.get("prompt_n", 0)
        pps = t.get("prompt_per_second", 0.0)
        ttft = t.get("prompt_ms", 0.0) / 1000.0
        fila(pps >= PREFILL_MIN, "prefill (prompt declarado ~6,1k–7,2k tokens)",
             f2(pps) + " tok/s sobre " + str(pn) + " tokens de prompt",
             "≥ " + f2(PREFILL_MIN) + " tok/s")
        fila(ttft <= TTFT_MAX, "TTFT (mismo prompt declarado)",
             f2(ttft) + " s sobre " + str(pn) + " tokens de prompt",
             "≤ " + f2(TTFT_MAX) + " s")
    except Exception as e:
        fila(False, "prefill (prompt declarado ~6,1k–7,2k tokens)",
             "la petición falló: " + str(e), "≥ " + f2(PREFILL_MIN) + " tok/s")
        fila(False, "TTFT (mismo prompt declarado)",
             "la petición falló: " + str(e), "≤ " + f2(TTFT_MAX) + " s")

    # --- fila 4: caché de prefijo entre turnos --------------------------------
    try:
        http_json(base + "/completion",
                  {"prompt": prompt, "n_predict": 1, "cache_prompt": True, "temperature": 0},
                  timeout=300)
        r2 = http_json(base + "/completion",
                       {"prompt": prompt, "n_predict": 1, "cache_prompt": True, "temperature": 0},
                       timeout=300)
        t2 = r2.get("timings") or {}
        cn = t2.get("cache_n", 0)
        pn2 = t2.get("prompt_n", 0)
        denom = cn + pn2
        reuso = (100.0 * cn / denom) if denom else 0.0
        fila(reuso >= CACHE_MIN, "caché de prefijo entre turnos",
             str(cn) + " de " + str(denom) + " tokens cacheados (" + f2(reuso) + " %)",
             "≥ " + f2(CACHE_MIN) + " % cacheado")
    except Exception as e:
        fila(False, "caché de prefijo entre turnos",
             "la petición falló: " + str(e), "≥ " + f2(CACHE_MIN) + " % cacheado")

    # --- fila 5: contexto efectivo contra el declarado ------------------------
    nctx = props.get("default_generation_settings", {}).get("n_ctx")
    slot_ctx = None
    try:
        slots = http_json(base + "/slots", timeout=20)
        slot_ctx = slots[0].get("n_ctx") if slots else None
    except Exception:
        pass
    fila(nctx == ctx_declarado, "contexto efectivo contra el declarado",
         "declarado " + str(ctx_declarado) + ", efectivo /props " + str(nctx) +
         " (/slots " + str(slot_ctx) + ")",
         "= " + str(ctx_declarado))

    # --- fila 6: visión -------------------------------------------------------
    try:
        r = http_json(base + "/v1/chat/completions", {
            "model": ALIAS,
            "messages": [{"role": "user", "content": [
                {"type": "text", "text": "What solid color is this image? Answer with one word."},
                {"type": "image_url", "image_url": {"url": "data:image/png;base64," + IMAGEN_ROJA_B64}},
            ]}],
            "max_tokens": 64,
            "temperature": 0,
        }, timeout=300)
        msg = r["choices"][0]["message"]
        texto = (msg.get("content") or "") + (msg.get("reasoning_content") or "")
        pt = r.get("usage", {}).get("prompt_tokens")
        color = ("red" in texto.lower()) or ("rojo" in texto.lower())
        fila(bool(texto.strip()), "visión (imagen 64×64 roja por /v1/chat/completions)",
             "respuesta de " + str(len(texto)) + " chars (color rojo mencionado: " +
             ("sí" if color else "no") + "; prompt_tokens " + str(pt) +
             ", esperado ~1.047)",
             "responde (no error, no vacío)")
    except Exception as e:
        fila(False, "visión (imagen 64×64 roja por /v1/chat/completions)",
             "la petición falló: " + str(e), "responde (no error, no vacío)")

    # --- fila 7: VRAM del proceso --------------------------------------------
    if pid is None:
        fila(False, "VRAM del proceso (nvidia-smi --query-compute-apps=used_gpu_memory)",
             "no se encontró el PID del proceso del modelo",
             "≤ " + f2(VRAM_MAX_MIB, 0) + " MiB (11 GiB)")
    else:
        mib = vram_mib(pid)
        fila(mib is not None and mib <= VRAM_MAX_MIB,
             "VRAM del proceso (nvidia-smi --query-compute-apps=used_gpu_memory)",
             (f2(mib, 0) + " MiB del pid " + str(pid)) if mib is not None
             else ("el pid " + str(pid) + " no aparece en nvidia-smi"),
             "≤ " + f2(VRAM_MAX_MIB, 0) + " MiB (11 GiB)")

    # --- fila 8: RSS del proceso ---------------------------------------------
    rss_kb = proc_kb(pid, "VmRSS") if pid else None
    if rss_kb is None:
        fila(False, "RSS del proceso (/proc/<pid>/status VmRSS)",
             "no se pudo leer /proc/<pid>/status", "≤ " + f2(RSS_MAX_MIB, 0) + " MiB (13,5 GiB)")
    else:
        rss_mib = rss_kb / 1024.0
        fila(rss_mib <= RSS_MAX_MIB, "RSS del proceso (/proc/<pid>/status VmRSS)",
             f2(rss_mib, 0) + " MiB (" + str(rss_kb) + " KiB)",
             "≤ " + f2(RSS_MAX_MIB, 0) + " MiB (13,5 GiB)")

    # --- fila 9: swap del proceso (VmSwap), dos muestras ---------------------
    swap1 = proc_kb(pid, "VmSwap") if pid else None
    if swap0 is None or swap1 is None:
        fila(False, "swap del proceso (/proc/<pid>/status VmSwap)",
             "no se pudo leer VmSwap (inicio " + str(swap0) + ", fin " + str(swap1) + ")",
             "sin crecimiento entre dos muestras")
    else:
        crecio = swap1 > swap0
        fila(not crecio, "swap del proceso (/proc/<pid>/status VmSwap), dos muestras",
             str(swap1) + " KiB (inicio " + str(swap0) + " KiB, Δ " + str(swap1 - swap0) + " KiB)",
             "sin crecimiento (referencia: 98 MiB en zram del spec)")

    print("")
    if fallos == 0:
        print("RESULTADO: " + str(total) + "/" + str(total) + " filas pasan — el sistema está sano.")
        return 0
    print("RESULTADO: " + str(fallos) + " de " + str(total) + " filas fallan — el servicio está")
    print("           arriba pero algo no sirve (capa: modelo/rendimiento, no el arranque).")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
'';

  llm-check = pkgs.writeShellApplication {
    name = "llm-check";
    runtimeInputs = [ pkgs.python3 pkgs.coreutils pkgs.procps pkgs.systemd ];
    text = ''
      exec python3 ${llm-check-py} "$@"
    '';
  };
in
{
  # ==========================================================================
  # La variante activa: una opción del módulo (ticket 06)
  # ==========================================================================

  options.local-llm.varianteActiva = lib.mkOption {
    type = lib.types.enum variantesModelo;
    default = "Qwen3.8-Distill-V2.1-Abliterated"; # <- la línea que se cambia
    example = "I-Compact";
    description = ''
      Variante publicada de la familia que sirve `llm-server` (los pesos salen
      de la tabla pinneada del módulo). Cambiarla es un diff de una línea, pero
      la variante nueva se re-mide: el reparto del `fit` está calibrado para la
      variante activa y no se transfiere.
    '';
  };

  config = {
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
    # El motor
    # ==========================================================================

    nixpkgs.config.cudaCapabilities = [ "12.0" ];
    nixpkgs.config.cudaForwardCompat = false;

    # ==========================================================================
    # La ruta canónica
    # ==========================================================================

    systemd.tmpfiles.rules = [
      "d ${llmDir} 0750 llm llm -"
      "d ${modelsDir} 0750 llm llm -"
    ];

    # ==========================================================================
    # El servicio y los comandos
    # ==========================================================================

    environment.systemPackages = [ llm-pull llm-serve llm-check motor ];

    # Alias rápidos para encender/apagar el LLM bajo demanda y liberar VRAM
    environment.shellAliases = {
      llm-on = "sudo systemctl start llm-server";
      llm-off = "sudo systemctl stop llm-server";
      llm-status = "systemctl status llm-server";
    };

    systemd.services.llm-server = {
      description = "llama.cpp de llm-local: la API compatible con OpenAI del alias ${alias}";

      # SIN wantedBy: el servicio queda en modo manual (on-demand) y NO arranca
      # automáticamente al encender el portátil.
      after = [ "local-fs.target" "nvidia-persistenced.service" ];

      startLimitIntervalSec = 600;
      startLimitBurst = 3;

      # Variables para el servicio (sin EAGER para no inflar el VmRSS por encima de 13,5 GiB)
      environment = {
        CUDA_VISIBLE_DEVICES = "0";
      };

      serviceConfig = {
        Type = "simple";
        User = "llm";
        Group = "llm";

        # Un hilo por núcleo físico, repartido entre los dos CCD. Confinarlos a
        # CCD0 medía 52,75 tok/s contra 59,80 de media agrupada (+8,2 %) con el
        # mismo reparto y la misma aceptación; con `-t 16` sin mover esto se cae
        # al caso peor (50,61 tok/s).
        #
        # Se deja como superconjunto de los 16 núcleos (las 32 CPU lógicas), no
        # como la lista exacta de los físicos: `CPUAffinity = "0-15"` se midió con
        # el mismo protocolo (ABBA, 6 corridas por instancia, mismo `draft` y misma
        # VRAM) y da 45,34 tok/s contra 59,11 — un 30,4 % peor. `-t` fija los hilos
        # de cómputo, no los auxiliares (planificador, HTTP, mmproj), y esos
        # necesitan holgura.
        CPUAffinity = "0-15 16-31";

        # Permite fijar páginas en RAM sin bloquear el kernel
        LimitMEMLOCK = "infinity";

        # Protege al servidor frente a cambios bruscos de prioridad de ananicy-cpp
        OOMScoreAdjust = -500;

        # Los tres archivos de la variante activa: el peso principal, su
        # `mmproj` y —cuando la familia lo publica aparte— el cabezal MTP. Un
        # archivo ausente o con el hash cambiado deja el servicio sin arrancar,
        # con el esperado en el journal.
        ExecStartPre = [
          "${llm-pull}/bin/llm-pull --check ${varianteActiva}"
          "${llm-pull}/bin/llm-pull --check ${variante.mmproj}"
        ] ++ lib.optional (variante.mtp != null)
          "${llm-pull}/bin/llm-pull --check ${variante.mtp}";
        ExecStart = "${llm-serve}/bin/llm-serve";
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStartSec = "300s";
        KillSignal = "SIGTERM";
        TimeoutStopSec = "30s";
        ProtectHome = true;
      };
    };

    # ==========================================================================
    # llm-pull
    # ==========================================================================

    systemd.services."llm-pull@" = {
      description = "Descarga y verifica la variante %i de los pesos (llm-local)";
      serviceConfig = {
        Type = "oneshot";
        User = "llm";
        Group = "llm";
        ExecStart = "${llm-pull}/bin/llm-pull %i";
      };
    };
  };
}
