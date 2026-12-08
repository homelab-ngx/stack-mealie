# stack-mealie

[Mealie](https://mealie.io), a recipe manager and meal planner, as a stack
for [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx). It is built
from nixpkgs and keeps its data in SQLite.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-mealie`, or
   Add stack on the dashboard's Stacks page.
2. To sign in through your OIDC provider, set its three variables now
   (see below).
3. Approve the grants and start the stack.
4. Open `https://recipes.<your domain>` and sign in as
   `changeme@example.com` with the password `MyPassword`, the admin account
   Mealie makes on its first start. Change that email and password at once
   under your profile.

Sign-up is off: the admin adds users, or sends them an invite link, under
the admin pages' Users.

## Sign in through your OIDC provider

Any provider that serves `/.well-known/openid-configuration` works.

1. In your provider, add a client with a client secret and the redirect URL
   `https://recipes.<your domain>/login`.
2. Mealie asks for the scopes `openid email profile`. It matches each
   sign-in to a Mealie user by the `email` claim, and refuses one whose
   `email_verified` claim is not true. A new user's name comes from
   `preferred_username`.
3. Set `OIDC_ISSUER_URL` to the `issuer` its discovery document names
   (such as `https://auth.example.com`), `OIDC_CLIENT_ID` and
   `OIDC_CLIENT_SECRET` on the stack's page, or with
   `homelab stacks var set mealie <NAME> --value-stdin` (`--secret` for the
   secret).
4. Restart `mealie.service` on the stack's page, or
   `homelab services restart mealie-mealie`. Mealie reads the three values
   at start. All three must be set, or the login page shows no OIDC button.

Every account the provider lets through becomes a Mealie user at its first
sign-in, so limit who may use the client in your provider. An existing
Mealie user with the same email is signed in as that user, the admin
included.

A provider served by the same host, or on the internet, needs no grant.
One elsewhere on your network needs an egress grant:
`homelab stacks egress add mealie <address> 443/tcp`.

## Backup and restore

The database is backed up as a copy, `mealie.db` in `/var/backup/mealie`,
made with SQLite's backup command while Mealie runs. The live database is
left out, since a file copy of it can catch a write halfway. The rest of
`/var/lib/private/mealie` is copied as it is: the recipe images, the
profile pictures, `.secret` (the key that signs sign-in tokens) and the
backups made in Mealie's admin pages.

To restore, or to move an existing install in:

1. Stop `mealie.service` on the stack's page, or
   `homelab services stop mealie-mealie`.
2. Restore both folders from your backup. Then copy
   `/var/backup/mealie/mealie.db` over `/var/lib/private/mealie/mealie.db`,
   keeping the owner of that folder. From an existing install that uses
   SQLite, copy its data folder's contents there instead.
3. Start the service.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

Mealie self-hosted recipe manager and meal planner.

## Services

- [Mealie](https://mealie.io) (`mealie.service`): Self-hosted recipe manager and meal planner that imports recipes from URLs.

## Grants

You approve each of these before the stack starts.

- Route: `recipes.<your domain>` to port 9000 in the stack.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `OIDC_ISSUER_URL` | env | no |  | Your OIDC provider's issuer URL, such as https://auth.example.com. Set it with the two below to sign in through the provider. |
| `OIDC_CLIENT_ID` | env | no |  | The client ID the provider gave Mealie. |
| `OIDC_CLIENT_SECRET` | secret | no |  | The client secret the provider gave Mealie. |

## Backup

The stack recommends these folders. None is backed up until you add it to a backup.

- Database copy: `/var/backup/mealie` in the stack.
- Mealie data: `/var/lib/private/mealie` in the stack.
  - Without `/mealie.db*`. The live database. The database copy covers it.
  - Without `/.temp/**`. Temporary files.
  - Without `/mealie.log*`. Logs.

A backup run starts `mealie-dump.service` in the stack and waits for it before it copies.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `mealie.service` is active.
- Port 9000 answers at `/api/app/about`.

Manifest version 1.1, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).
