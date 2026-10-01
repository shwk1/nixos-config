{ pkgs, ... }:

{
  # Habilitar Redis local (recomendado para caché y rate limiting de SearXNG)
  services.searx = {
    enable = true;
    package = pkgs.searxng;
    redisCreateLocally = true;

    settings = {
      # Configuración del servidor
      server = {
        port = 8888;
        bind_address = "127.0.0.1";
        # Genera una clave aleatoria (ej: con `openssl rand -hex 32`)
        secret_key = "78a37b6c6a7fafa87e1a848534edf0fd29541ed49a8f778d9a0ff8c291df7888";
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
