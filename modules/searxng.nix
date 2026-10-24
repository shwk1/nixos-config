{ pkgs, ... }:

{
  # Local Redis (cache and rate limiting for SearXNG).
  services.searx = {
    enable = true;
    package = pkgs.searxng;
    redisCreateLocally = true;

    # The secret is not stored here or in the store (world-readable): systemd
    # reads it as root from this env file (0400, outside the repo) and
    # `searx-init` substitutes `$SEARXNG_SECRET` with envsubst when generating
    # settings.yml in /run/searx.
    environmentFile = "/var/lib/searx/searx.env";

    settings = {
      # Server
      server = {
        port = 8888;
        bind_address = "127.0.0.1";
        # Replaced by envsubst from $SEARXNG_SECRET in the environmentFile.
        secret_key = "$SEARXNG_SECRET";
      };

      # Search options
      search = {
        safe_search = 0; # 0: off, 1: moderate, 2: strict
        autocomplete = "duckduckgo";
        default_lang = "es";
        formats = [
          "html"
          "json"
        ];
      };

      # Enabled engines
      engines = [
        { name = "duckduckgo"; engine = "duckduckgo"; disabled = false; }
        { name = "google"; engine = "google"; disabled = false; }
        { name = "brave"; engine = "brave"; disabled = false; }
        { name = "wikipedia"; engine = "wikipedia"; disabled = false; }
        { name = "github"; engine = "github"; disabled = false; }
      ];

      # UI
      ui = {
        theme_args.simple_style = "dark";
        infinite_scroll = true;
      };
    };
  };
}
