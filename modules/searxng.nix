{ pkgs, ... }:

{
  # Habilitar Redis local (recomendado para caché y rate limiting de SearXNG)
  services.searx = {
    enable = true;
    package = pkgs.searxng;
    redisCreateLocally = true;

    # El secreto no vive acá ni en el store (world-readable): systemd lo lee como
    # root de este env file (0400, fuera del repo) y `searx-init` sustituye
    # `$SEARXNG_SECRET` con envsubst al generar settings.yml en /run/searx.
    environmentFile = "/var/lib/searx/searx.env";

    settings = {
      # Configuración del servidor
      server = {
        port = 8888;
        bind_address = "127.0.0.1";
        # Sustituida por envsubst desde $SEARXNG_SECRET del environmentFile
        secret_key = "$SEARXNG_SECRET";
      };

      # Opciones generales de búsqueda
      search = {
        safe_search = 0; # 0: Off, 1: Moderate, 2: Strict
        autocomplete = "duckduckgo";
        default_lang = "es";
        formats = [
          "html"
          "json"
        ];
      };

      # Motores de búsqueda activos
      engines = [
        { name = "duckduckgo"; engine = "duckduckgo"; disabled = false; }
        { name = "google"; engine = "google"; disabled = false; }
        { name = "brave"; engine = "brave"; disabled = false; }
        { name = "wikipedia"; engine = "wikipedia"; disabled = false; }
        { name = "github"; engine = "github"; disabled = false; }
      ];

      # Interfaz visual
      ui = {
        theme_args.simple_style = "dark";
        infinite_scroll = true;
      };
    };
  };
}
