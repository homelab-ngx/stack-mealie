{ pkgs, ... }:

# Mealie from nixpkgs' module, with its SQLite database.
#
# The module runs it with DynamicUser, so its data is in
# /var/lib/private/mealie (/var/lib/mealie is a link to it): mealie.db
# holds the recipes, users, households and settings; recipes/ holds each
# recipe's images and assets, users/ the profile pictures, and .secret the
# key that signs sign-in tokens. backups/ holds the backups made in
# Mealie's own admin pages.

let
  dataDir = "/var/lib/private/mealie";
  dumpDir = "/var/backup/mealie";
  port = 9000;

  # A copy of the database, made with SQLite's backup API, so a backup never
  # holds it caught halfway through a write.
  dumpDb = pkgs.writeShellScript "mealie-dump" ''
    set -eu
    install -d -m 0700 ${dumpDir}
    db=${dataDir}/mealie.db
    if [ ! -f "$db" ]; then
      echo "no database yet"
      exit 0
    fi
    rm -f ${dumpDir}/mealie.db.new
    ${pkgs.sqlite}/bin/sqlite3 "$db" ".backup '${dumpDir}/mealie.db.new'"
    mv ${dumpDir}/mealie.db.new ${dumpDir}/mealie.db
  '';

  # Mealie's address, and sign-in through an OIDC provider when
  # OIDC_ISSUER_URL, OIDC_CLIENT_ID and OIDC_CLIENT_SECRET are set. Mealie
  # reads these from its environment at start. Runs as root ("+"), since
  # /run/secrets is root's; systemd reads the file before Mealie starts.
  startEnv = pkgs.writeShellScript "mealie-env" ''
    set -eu
    value() { if [ -s "/run/secrets/$1" ]; then cat "/run/secrets/$1"; fi; }
    # A value in double quotes for an EnvironmentFile.
    quote() { printf '"%s"' "$(printf '%s' "$1" | sed 's/[\\"`$]/\\&/g')"; }
    env=/run/mealie/start.env
    rm -f "$env"
    umask 077
    domain=$(value HOMELAB_DOMAIN)
    issuer=$(value OIDC_ISSUER_URL)
    client=$(value OIDC_CLIENT_ID)
    secret=$(value OIDC_CLIENT_SECRET)
    {
      echo "BASE_URL=$(quote "https://recipes.$domain")"
      if [ -n "$issuer" ] && [ -n "$client" ] && [ -n "$secret" ]; then
        echo "OIDC_AUTH_ENABLED=true"
        echo "OIDC_CONFIGURATION_URL=$(quote "''${issuer%/}/.well-known/openid-configuration")"
        echo "OIDC_CLIENT_ID=$(quote "$client")"
        echo "OIDC_CLIENT_SECRET=$(quote "$secret")"
      fi
    } > "$env"
  '';
in
{
  services.mealie = {
    enable = true;
    # Caddy and the health probe reach it on the stack's address.
    listenAddress = "0.0.0.0";
    inherit port;
    settings = {
      # Set at start from the host's domain, in mealie-env.
      BASE_URL = null;
      ALLOW_SIGNUP = false;
    };
  };

  systemd.services.mealie.serviceConfig = {
    RuntimeDirectory = "mealie";
    ExecStartPre = [ "+${startEnv}" ];
    EnvironmentFile = [ "-/run/mealie/start.env" ];
    # Mealie reads a setting from /run/secrets/<NAME> when it can, and would
    # fail on the stack's files there, which only root may read.
    InaccessiblePaths = [ "-/run/secrets" ];
  };

  systemd.services.mealie-dump = {
    description = "Copy Mealie's database for a backup";
    path = [ pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = dumpDb;
    };
  };

  environment.systemPackages = [ pkgs.sqlite ];
}
