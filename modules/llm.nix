# modules/llm.nix — local LLM feature (llama.cpp + CUDA)
#
# Weights live in /mnt/data/llm/models, owned by the `llm` system user: outside
# the Nix store (mutable, GC would collect it), outside the 0700 home, and off
# the system SSD (multi-GB downloads wore nvme1). Every
# file is verified against a pinned sha256.
#
# `llm-pull` downloads and verifies; `llm-serve` is the single flag seam (also
# the service ExecStart); `llm-server` is the on-demand service that re-checks
# its three files before starting; `llm-check` verifies nine performance rows.
#
# The active variant is `local-llm.varianteActiva`; switching is a one-line diff.

{ config, pkgs, lib, ... }:

let

  # ==========================================================================
  # Weights: location and pinned variants
  # ==========================================================================

  # Canonical path: outside home and outside the store.
  llmDir = "/mnt/data/llm";
  modelsDir = "${llmDir}/models";

  # Published repositories. URLs use `resolve/main`, but the pinned sha256 is
  # what matters, not the path.
  #
  #   sc117     — Qwen3.6-35B-A3B APEX family, rev `313e55f6…` (2026-10-03).
  #   isvalorum — Qwen3.8 Distill APEX-I-MiniPlus V2.1 Abliterated, rev
  #               `24b38053…` (2026-10-16); MTP head and `mmproj` are separate
  #               files with their own sha256.
  repos = {
    sc117 = "https://huggingface.co/SC117/Qwen3.6-35B-A3B-uncensored-heretic-Native-MTP-Preserved-APEX-GGUF";
    isvalorum = "https://huggingface.co/IsValorum/Qwen3.8-35B-A3B-Distill-MTP-APEX-I-MiniPlus-V2.1-Abliterated-GGUF";
  };
  baseName = "Qwen3.6-35B-A3B-uncensored-heretic-Native-MTP-Preserved";

  # Pinned variant table: name -> { repo, published file, bytes, sha256, and
  # attachments: `mmproj` always, `mtp` when the head is published separately
  # (`null` when embedded, as in the SC117 family).
  #
  # Sizes and hashes match the Hugging Face CDN `x-linked-size`/`x-linked-etag`
  # headers and the local `sha256sum` of files already on disk. File names are
  # kept exactly as published; nothing is renamed.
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
    # Default variant: Qwen3.8 distill on the 35B-A3B mold, abliterated, with
    # the MTP head published separately. Measured against `I-Compact` in the
    # same session: faster and lower RSS, at the cost of lower draft acceptance
    # (62 % vs 73 %) — the draft takes VRAM the main model gives up.
    "Qwen3.8-Distill-V2.1-Abliterated" = {
      repo = "isvalorum";
      archivo = "Qwen3.8-35B-A3B-Distill.APEX-I-MiniPlus-V2.1-Abliterated.gguf";
      bytes = 14658690144;
      sha256 = "0dae47840f8115d894e74c5cd1a6aca27e01feaa4f07890a50bdcf7db4c56227";
      mmproj = "mmproj-isvalorum";
      mtp = "mtp-isvalorum-Q4_0";
    };
  };

  # Attachments are not selectable variants: the vision projector and, when the
  # family publishes it, the MTP head. Pinned too, so pull and verify are the
  # same operation.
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
    # The Q8_0 head was discarded by measurement, not preference: its 1.99 GB
    # evict host layers and cost 20 % speed (50.50 vs 63.21 tok/s) with nearly
    # the same acceptance (63.5 % vs 61 %). Not pinned because it is not used.
  };

  # Variant names: the option type is derived from this table, so adding a
  # variant does not require declaring it twice.
  variantesModelo = lib.attrNames variantes;

  # Flat list of every file `llm-pull` can fetch or verify (variants plus
  # attachments), with the URL resolved. The bash `case` is generated from it,
  # so adding a file to the tables does not touch the script.
  archivos = variantes // complementos;
  casosArchivos = lib.concatStringsSep "\n" (
    lib.mapAttrsToList
      (nombre: v: "      ${nombre}|${v.archivo}) archivo=\"${v.archivo}\"; bytes_pin=\"${toString v.bytes}\"; sha_pin=\"${v.sha256}\"; url_base=\"${repos.${v.repo}}/resolve/main\" ;;")
      archivos
  );

  # ==========================================================================
  # The engine
  # ==========================================================================

  # llama.cpp with CUDA from the flake-pinned nixpkgs. `llama-cpp-cuda` is
  # `llama-cpp.override { cudaSupport = true; }`: CUDA is requested at the use
  # site, not globally.
  #
  # Architecture narrowing comes from `nixpkgs.config` in the body: with
  # `cudaCapabilities = [ "12.0" ]` and `cudaForwardCompat = false`, the
  # cmake arch string is `120` instead of nine architectures.
  #
  # The engine version must stay the measured one: `0.6.0`, build 11429,
  # commit d812350.
  motor = pkgs.llama-cpp-cuda;

  # ==========================================================================
  # Active variant and stable alias
  # ==========================================================================

  # The variant served today, read from `local-llm.varianteActiva`; everything
  # else reads from here, so there is no second path to keep in sync.
  #
  # The `--fit on` split is **calibrated for the measured variant** and does not
  # transfer: a variant of a different size must be re-measured.
  varianteActiva = config.local-llm.varianteActiva;
  variante = variantes.${varianteActiva};
  modeloActivo = "${modelsDir}/${variante.archivo}";
  mmprojActivo = "${modelsDir}/${complementos.${variante.mmproj}.archivo}";

  # The MTP head as a separate file exists only in families that publish it
  # that way. `lineaMtp` is interpolated in `llm-serve`: when the variant embeds
  # it, the whole line disappears and the trailing indent keeps the next line
  # aligned.
  mtpActivo = lib.optionalString (variante.mtp != null) "${modelsDir}/${complementos.${variante.mtp}.archivo}";
  # Assembled in parts —backslash, newline and indent explicit— because a
  # trailing backslash inside a quoted Nix string is lost and the line
  # continuation never reaches the script (shellcheck flags it).
  barra = "\\";
  sangria = "        ";
  lineaMtp =
    if variante.mtp != null
    then "-md \"" + mtpActivo + "\" " + barra + "\n" + sangria
    else "";

  # The alias the API exposes. It is the contract with clients already pointing
  # at it: do not change it without changing them.
  alias = "Qwen3.8-35B-A3B-Distill-APEX-I-MiniPlus-Abliterated";

  # Declared port and context. `llm-check` compares the served values against
  # them; `llm-serve` interpolates the same numbers instead of repeating them.
  puerto = 8080;
  nCtxDeclarado = 65536;

  # ==========================================================================
  # llm-serve: single flag seam
  # ==========================================================================

  # Every measured flag lives here and nowhere else: this is both the service
  # `ExecStart` (the unit adds no flags) and the manual debug command:
  #
  #   llm-serve             # serve the API on 127.0.0.1:8080
  #   llm-serve -lv 4       # same server, with the `fit` split in the log
  #
  # Flags are the measured baseline from `~/models/server.sh`, unchanged except
  # threads: `--fit on` chooses the split (no `-ngl`, no `--n-cpu-moe`), and
  # `--load-mode none` (no mmap) is the measured RSS/swap configuration.
  #
  # `-t 16` —and the two-CCD affinity in the unit— replaces the unmeasured
  # `server.sh` threads. Same split and draft acceptance: `-t 8` on CCD0 gave
  # 52.75 tok/s, `-t 16` across both CCDs 61.82 and 56.82, `-t 16` on a single
  # CCD 50.61. Grouped rounds: 55.26 (n=18) vs 59.80 (n=15), +8.2 %, Welch
  # t=3.39, df=24; the single-CCD case loses 8.4 %. The mechanism is one thread
  # per physical core across both CCDs, not the thread count: 16 threads on 8
  # physical cores contend for SMT siblings.
  # Flags and the unit's `CPUAffinity` are one lever: move one without the other
  # and the worst case returns.
  #
  # Stop the server with `systemctl stop llm-server` (Ctrl-C if started by
  # hand): that frees the VRAM. No `killall -9`.
  #
  # Port 8080 is exclusive: while `llm-server` is up, `~/models/server.sh` does
  # not run, and vice versa.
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

  # Resumable download verified against the pinned hash. Renames to the final
  # name only when sha256 and size match; otherwise it reports expected vs
  # actual, keeps the `.part` and fails without renaming.
  #
  # Writes to the canonical path owned by `llm:llm`, so run it as root, as
  # `llm`, or through the oneshot unit (output lands in the journal):
  #   systemctl start 'llm-pull@I-Quality.service'
  llm-pull = pkgs.writeShellApplication {
    name = "llm-pull";
    runtimeInputs = [ pkgs.aria2 pkgs.coreutils ];
    text = ''
      set -euo pipefail

      dest="${modelsDir}"
      # Each table entry carries its own repo, so the default stays empty and
      # the `case` below sets it; an explicit `--url` still wins over both.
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

      # Pinned table: variant (or published file name) -> file, bytes, sha256
      # and the repo it comes from.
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

      # `--bytes` must be an integer; otherwise the size comparison fails with a
      # raw bash error and the exit code reserved for mismatches.
      case "$bytes_esperado" in
        *[!0-9]*)
          echo "llm-pull: --bytes tiene que ser un número entero, no «$bytes_esperado»" >&2
          exit 2 ;;
      esac

      destino="$dest/$archivo"
      parte="$destino.part"
      rota="$parte.corrupto"

      verifica() {
        # verifica <path>: prints expected vs actual; exits 0 when both match.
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

      # Environment errors (cannot create the directory or rename) exit 2, so a
      # programmatic consumer can tell them from a hash mismatch (1).
      falla_entorno() {
        echo "llm-pull: $1" >&2
        exit 2
      }

      # A `.part` that already matches the pin is the file: rename it and stop
      # without downloading a byte. Returns 0 when accepted.
      acepta_parte() {
        verifica "$parte" || return 1
        mv -f "$parte" "$destino" || falla_entorno "no se pudo renombrar $parte a $destino"
        echo "llm-pull: el .part ya verificaba; renombrado a $destino"
        return 0
      }

      # --- verify only ------------------------------------------------------
      if [ "$solo_check" = "si" ]; then
        if [ -f "$destino" ]; then
          if verifica "$destino"; then
            echo "llm-pull: OK"
            exit 0
          fi
          echo "llm-pull: DISCREPANCIA: $destino no corresponde al pin" >&2
          exit 1
        fi
        # A complete `.part` is the file: a run that died between download and
        # rename left it there. A status check cannot say "missing" with the
        # bytes already on disk.
        if [ -f "$parte" ]; then
          if acepta_parte; then
            exit 0
          fi
          tam_parte=$(stat -c %s "$parte") || falla_entorno "no se pudo leer $parte"
          # Full size but not verifying is corrupt, not incomplete: same rule
          # as the download path, which rotates it (-ge there too).
          if [ "$tam_parte" -ge "$bytes_esperado" ]; then
            echo "llm-pull: DISCREPANCIA: $parte tiene $tam_parte B, el pin espera $bytes_esperado B y no verifica" >&2
            exit 1
          fi
          echo "llm-pull: el .part está incompleto: $parte tiene $tam_parte B de $bytes_esperado B" >&2
          exit 3
        fi
        echo "llm-pull: falta $destino" >&2
        echo "llm-pull: esperaba $archivo, $bytes_esperado B, sha256 $sha_esperado" >&2
        exit 4
      fi

      # --- download ---------------------------------------------------------
      # A file outside the table has no repo: without --url the URL would be
      # "/<file>" and aria2c would fail as an "incomplete download" (exit 3).
      if [ -z "$url_base" ] && [ "$url" = "/$archivo" ]; then
        echo "llm-pull: $nombre no está en la tabla pinneada; hay que dar --url" >&2
        exit 2
      fi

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
        # A `.part` that already verifies is the file (a previous run died
        # between download and rename): rename it without downloading.
        if acepta_parte; then
          exit 0
        fi
        tam_parte=$(stat -c %s "$parte") || falla_entorno "no se pudo leer $parte"
        if [ "$tam_parte" -ge "$bytes_esperado" ]; then
          # Cannot resume: the `.part` reached (or passed) the final size with
          # the wrong content — aria2c downloads in chunks with
          # `--file-allocation=none`, so a network cut leaves a sparse file at
          # full size and resume fails forever. Rotate it; the bytes stay in
          # `.part.corrupto`.
          echo "llm-pull: el .part tiene $tam_parte B y el pin espera $bytes_esperado B, pero no verifica: se rota a $rota y se baja de nuevo"
          mv -f "$parte" "$rota" || falla_entorno "no se pudo rotar $parte a $rota"
          if [ -f "$parte.aria2" ]; then
            mv -f "$parte.aria2" "$rota.aria2" || falla_entorno "no se pudo rotar $parte.aria2 a $rota.aria2"
          fi
        else
          echo "llm-pull: reanudando desde $parte ($tam_parte B ya presentes)"
        fi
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

      if verifica "$parte"; then
        mv -f "$parte" "$destino" || falla_entorno "no se pudo renombrar $parte a $destino"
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
# llm-check — verifier for the nine performance rows of llm-local.
#
# Talks only to the HTTP API, nvidia-smi, /proc and the service state.
# Prints each row's raw figure next to its threshold: a "pass" without the
# figure is not evidence.
#
# Exit codes:
#   0  all healthy
#   1  service responds but some row fails (includes "model not responding"
#      and effective context different from declared)
#   2  service absent: nothing listening on the endpoint
#   3  command-line misuse

import base64
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request

ALIAS = "${alias}"
N_CTX_DECLARADO = ${toString nCtxDeclarado}
PUERTO = ${toString puerto}

# --- thresholds ---------------------------------------------------------------
# Calibrated 2026-10-16 on the default variant (14.66 GB + MTP Q4_0 + mmproj
# Q8_0) with `-t 16` across both CCDs: decode 65.83 tok/s (alarm at 60, ~91 %
# of measured, so the `fit` draw can move acceptance ~4 points without
# tripping), prefill 1,998.6 tok/s, TTFT 3.46 s, 99.94 % prefix cache,
# 9,920 MiB VRAM, 11,368 MiB RSS.
# The frozen ticket-010 pair (60.64 with MTP vs 56.65 without) is the record of
# that ticket, not today's pair. Draft counters, not tok/s, distinguish MTP loss.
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

    # --- service ----------------------------------------------------------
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

    # --- /props (the model answers the API) --------------------------------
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

    # --- row 1: decode with MTP, A/B by counters --------------------------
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
        chat(32, timeout=180)   # warm-up: leaves the prefix in cache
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

    # --- rows 2 and 3: prefill and TTFT with the declared prompt ----------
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

    # --- row 4: prefix cache between turns --------------------------------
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

    # --- row 5: effective context vs declared -----------------------------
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

    # --- row 6: vision ----------------------------------------------------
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

    # --- row 7: process VRAM ----------------------------------------------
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

    # --- row 8: process RSS -----------------------------------------------
    rss_kb = proc_kb(pid, "VmRSS") if pid else None
    if rss_kb is None:
        fila(False, "RSS del proceso (/proc/<pid>/status VmRSS)",
             "no se pudo leer /proc/<pid>/status", "≤ " + f2(RSS_MAX_MIB, 0) + " MiB (13,5 GiB)")
    else:
        rss_mib = rss_kb / 1024.0
        fila(rss_mib <= RSS_MAX_MIB, "RSS del proceso (/proc/<pid>/status VmRSS)",
             f2(rss_mib, 0) + " MiB (" + str(rss_kb) + " KiB)",
             "≤ " + f2(RSS_MAX_MIB, 0) + " MiB (13,5 GiB)")

    # --- row 9: process swap (VmSwap), two samples ------------------------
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
  # Active variant (module option)
  # ==========================================================================

  options.local-llm.varianteActiva = lib.mkOption {
    type = lib.types.enum variantesModelo;
    default = "Qwen3.8-Distill-V2.1-Abliterated"; # <- the line you change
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
    # Service user owning the canonical path
    # ==========================================================================

    users.groups.llm = { };

    users.users.llm = {
      isSystemUser = true;
      group = "llm";
      home = llmDir;
      description = "Dueño de los pesos de llm-local en ${modelsDir}";
    };

    # ==========================================================================
    # The engine
    # ==========================================================================

    nixpkgs.config.cudaCapabilities = [ "12.0" ];
    nixpkgs.config.cudaForwardCompat = false;

    # ==========================================================================
    # Canonical path
    # ==========================================================================

    systemd.tmpfiles.rules = [
      "d ${llmDir} 0750 llm llm -"
      "d ${modelsDir} 0750 llm llm -"
    ];

    # ==========================================================================
    # Service and commands
    # ==========================================================================

    environment.systemPackages = [ llm-pull llm-serve llm-check motor ];

    # Quick aliases to start/stop the LLM on demand and free VRAM.
    environment.shellAliases = {
      llm-on = "sudo systemctl start llm-server";
      llm-off = "sudo systemctl stop llm-server";
      llm-status = "systemctl status llm-server";
    };

    systemd.services.llm-server = {
      description = "llama.cpp de llm-local: la API compatible con OpenAI del alias ${alias}";

      # No wantedBy: manual, on-demand service; it does NOT start at boot.
      after = [ "local-fs.target" "nvidia-persistenced.service" ];
      unitConfig.RequiresMountsFor = [ llmDir ];

      startLimitIntervalSec = 600;
      startLimitBurst = 3;

      # No EAGER: keeps VmRSS under 13.5 GiB.
      environment = {
        CUDA_VISIBLE_DEVICES = "0";
      };

      serviceConfig = {
        Type = "simple";
        User = "llm";
        Group = "llm";

        # One thread per physical core across both CCDs. Confined to CCD0 it
        # measured 52.75 tok/s vs 59.80 grouped (+8.2 %) with the same split
        # and acceptance; `-t 16` without this falls to the worst case (50.61).
        #
        # Left as the superset of all 32 logical CPUs, not the exact physical
        # list: `CPUAffinity = "0-15"` measured 45.34 vs 59.11 tok/s (30.4 %
        # worse). `-t` pins compute threads, not auxiliaries (scheduler, HTTP,
        # mmproj), and those need headroom.
        CPUAffinity = "0-15 16-31";

        # Allow page locking without blocking the kernel.
        LimitMEMLOCK = "infinity";

        # Shield the server from ananicy-cpp priority changes.
        OOMScoreAdjust = -500;

        # All three files of the active variant: main weight, `mmproj` and —
        # when published separately — the MTP head. A missing file or a changed
        # hash leaves the service down with the expectation in the journal.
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

        # Sandbox (ticket 09). The server only reads the weights under
        # /mnt/data/llm and listens on loopback; it writes nothing and needs no
        # capability. ProtectHome keeps the user's home out of reach and the
        # rest is the minimum that the HTTP + CUDA path needs.
        ProtectHome = true;
        ProtectSystem = "strict";
        PrivateTmp = true;
        NoNewPrivileges = true;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        CapabilityBoundingSet = "";
      };
    };

    # ==========================================================================
    # llm-pull
    # ==========================================================================

    systemd.services."llm-pull@" = {
      description = "Descarga y verifica la variante %i de los pesos (llm-local)";
      unitConfig.RequiresMountsFor = [ llmDir ];
      serviceConfig = {
        Type = "oneshot";
        User = "llm";
        Group = "llm";
        ExecStart = "${llm-pull}/bin/llm-pull %i";
      };
    };
  };
}
