# AwareRental

A Polish platform where Tenants (companies looking for warehouse or production space) find Properties on a map and write directly to the Property's Owner, with no broker in between. Owners list Properties and their Units, confirm availability, answer Inquiries and see Demand. Rental only; Poland only; the interface is in Polish.

The product spec (pages, filters, actions, open decisions) is the [AwareRental specification](https://claude.ai/artifact/HBPpxvDV94uBd2osNUYUoG). What is built so far is described in [ARCHITECTURE.md](ARCHITECTURE.md) and, story by story, in [docs/user-stories.md](docs/user-stories.md).

## What is built

- **For Tenants, no account:** a search with a map and filters (`/`, and one landing page per Voivodeship), a Property page with an Inquiry form, and a Space Request form that is matched to Owners' Properties.
- **For Owners, behind sign-in** (`/panel`): occupancy by Unit, availability confirmation, Inquiries with replies, Demand, missing rents, a five-step Add a Property form with Drafts and photos, and Unit imports from CSV or Excel files.
- **For an Owner's own system:** a JSON API that updates Units with an API Key ([docs/api/units.md](docs/api/units.md)).

Terms are defined in [CONTEXT.md](CONTEXT.md).

## Stack

- Elixir `~> 1.17`, Phoenix `~> 1.8.16`, Phoenix LiveView `~> 1.2.0`, served by Bandit
- Ecto with PostgreSQL
- Tailwind CSS v4 and esbuild; hand-written components on design tokens, no daisyUI
- Swoosh for email
- MapLibre GL (vendored) with OpenFreeMap tiles: free, no API key
- bcrypt (`bcrypt_elixir`) for Owner User passwords
- Oban for background jobs (emails, Space Request matching); no external API client

## Setup and run

Needs Elixir, Erlang/OTP and a local PostgreSQL that accepts the `postgres`/`postgres` user from `config/dev.exs`.

```sh
mix setup        # deps, database, migrations, seeds, assets
mix phx.server   # http://localhost:4000
```

`mix setup` runs `priv/repo/seeds.exs`, which loads example Owners, Properties and Units and one demo sign-in to the Owner panel. Development only: the seeds refuse to run outside dev and test, and the demo account must never exist in production. The example Properties alone can be loaded in production by hand, see [Deploy](#deploy).

| Demo sign-in (`/logowanie`) | |
|---|---|
| Email | `panel@awarerental.example` |
| Password | `panel-demo-haslo-1` |

The example data (`priv/repo/seeds/conversations.exs`) also gives the demo Owner (Panattoni) the design's Inquiries: a message with the Owner's reply, a visit request, Space Request Inquiries (one with a Tenant Advisor, one with a hidden company), every status from "Nowe" to "Zamknięte". It also adds 10 Space Requests from the last 30 days, matched to every Owner's Properties, so the Demand page shows shares; availability confirmation dates for the Properties available now (some over 14 days old, so "Potwierdź teraz" shows); and completion dates for those under construction or planned. People and companies are made up and every address ends in `.example`; the emails these create land in the local mailbox. To add it to a database seeded earlier, run `mix run priv/repo/seeds.exs`. Running it twice adds nothing.

In development, sent emails are at <http://localhost:4000/dev/mailbox> and LiveDashboard at <http://localhost:4000/dev/dashboard>.

## Configuration

### Environment variables

All are read in `config/runtime.exs`. Dev and test need none of them. `.env.example` lists them with a one-line explanation each; a local `.env` is git-ignored and docker-ignored.

| Variable | For | Without it |
|---|---|---|
| `DATABASE_URL` | Production database, e.g. `ecto://USER:PASS@HOST/DATABASE` | Prod fails to start |
| `SECRET_KEY_BASE` | Signing cookies and sessions | Prod fails to start |
| `BREVO_API_KEY` | Sending email through Brevo in production | Prod fails to start |
| `TEAM_EMAIL` | The team inbox for new Owner registrations and Call Requests (production; dev and test use `zespol@awarerental.example`) | Prod fails to start |
| `MAIL_FROM` | Sender of every email in production; must be verified in Brevo (dev and test use `kontakt@awarerental.example`) | `kontakt@awarerental.com` |
| `PHX_HOST` | Public host in generated URLs: links in emails (set-password links too), canonical URLs, social-preview tags, `/sitemap.xml`, `/robots.txt`; LiveView accepts connections from `https://PHX_HOST` and `https://www.PHX_HOST` | `awarerental.com` |
| `PORT` | HTTP port | `4000` |
| `PHX_SERVER` | Starts the endpoint in a release | The release serves nothing |
| `POOL_SIZE` | Database pool size | `10` |
| `ECTO_IPV6` | Connect to the database over IPv6 (`true` or `1`) | IPv4 |
| `DNS_CLUSTER_QUERY` | Node discovery for clustering | No clustering |
| `UPLOADS_DIR` | Directory where uploaded photos are stored and served from under `/uploads` | `/app/uploads` in the Docker image (a volume); `priv/static/uploads` inside a release run elsewhere |

### Application config

These are application config, not environment variables. Production email (Brevo, `MAIL_FROM`, `TEAM_EMAIL`), the host and the uploads directory are set from the environment above; see [Deploy](#deploy) for the rest.

| Key | Default | Change because |
|---|---|---|
| `config :aware_rental, :map_style_url` | OpenFreeMap's `positron` style | Only if the tile source changes; the browser loads it directly |

Other settings in `config/config.exs`: `:password_link_validity_hours` (24), `:availability_stale_after_days` (14) and the import reader limits under `config :aware_rental, AwareRental.Imports`.

## Operations

**Approving an Owner account.** There is no open sign-up (ADR-0002). An Owner registers at `/dla-wlascicieli`; the team gets an email at `:team_email` and, once the company is verified, approves the account:

```sh
mix aware_rental.approve_owner EMAIL
```

This marks the user approved and emails a single-use link to set a password. Run again for an approved user who has not set a password, it sends a fresh link.

- In production (a release has no Mix) run the same approval in the container's terminal: `/app/bin/approve_owner 'EMAIL'`. The team's registration email shows this command, ready to paste, in production and the Mix task elsewhere. See [Deploy](#deploy).
- In development the task runs in its own VM, so with the local mail adapter its email does not appear in the running server's `/dev/mailbox`. Use the demo sign-in above, or call `AwareRental.Accounts.approve_user/2` inside an `iex -S mix phx.server` session.

**Background jobs** (emails, Space Request matching) run in Oban inside the app: nothing extra to start. Its table comes with the migrations (`priv/repo/migrations/*_add_oban_jobs.exs`); the production container runs pending migrations on start.

**API Keys** are created, replaced and switched off by the Owner in the panel (`/panel/zrodla-danych`); see [docs/api/units.md](docs/api/units.md).

## Deploy

The `Dockerfile` builds a release image (the same setup as the owner's other app, dirmoon). On start the container runs pending migrations (`bin/migrate`), then serves plain HTTP on port 4000 (`bin/server`); HTTPS is the proxy's job, and the app redirects to HTTPS from the proxy's `X-Forwarded-Proto` header and sends HSTS. Production lives at `https://awarerental.com`; `www.awarerental.com` is redirected to it by the proxy, not by the app.

### First deploy on Coolify

1. **Database.** In the Coolify project, add a PostgreSQL database. Note its internal URL.
2. **Application.** Add the Git repository as an application with the **Dockerfile** build pack, port **4000** (Ports Exposes).
3. **Domains.** Set the domains to `https://awarerental.com` and `https://www.awarerental.com`, and turn on the redirect from `www` to the bare domain (Coolify's "Direction" setting: redirect to non-www). Two addresses serving the same pages count against the site in search engines.
4. **Environment variables** (without `export`; every one is explained in `.env.example`):
   - `DATABASE_URL`: the database's internal URL from step 1.
   - `SECRET_KEY_BASE`: the output of `mix phx.gen.secret` (or `openssl rand -base64 48`). Keep it: changing it signs everyone out.
   - `BREVO_API_KEY`: see Brevo below.
   - `TEAM_EMAIL`: the team inbox for new Owner registrations and Call Requests.
   - Optional: `MAIL_FROM` (default `kontakt@awarerental.com`), `PHX_HOST` (default `awarerental.com`), `POOL_SIZE` (default `10`).
   The release refuses to start without `DATABASE_URL`, `SECRET_KEY_BASE`, `BREVO_API_KEY` or `TEAM_EMAIL`, and says which one is missing.
5. **Persistent storage for photos.** Add a volume mounted at **`/app/uploads`** (the image sets `UPLOADS_DIR=/app/uploads` and declares it a volume). Without it, every uploaded photo vanishes on the next deploy. Prefer a named volume (Docker gives it the image's ownership); a host directory must be writable by the container's user `nobody`.
6. **Health check.** Turn it on with path `/up`, port `4000`, scheme `http`, expected status `200`. `/up` answers `ok` before any session, router or LiveView work and is excluded from the HTTPS redirect. It does not query the database: it says the app is up and serving, so a database hiccup does not restart the container (dirmoon has no health check; this choice is ours).
7. **DNS** (at the domain's registrar or DNS host): an `A` record for `awarerental.com` to the server's public IPv4 address, and an `AAAA` record to its IPv6 address if it has one; the same for `www.awarerental.com` (or a `CNAME` to `awarerental.com`). The values are the server's addresses as Coolify shows them. Coolify gets the HTTPS certificates once the records resolve.
8. **Brevo.** In Brevo, add and verify the domain `awarerental.com` (Senders, domains & dedicated IPs > Domains): Brevo shows a verification code and the SPF, DKIM (and suggested DMARC) records to add at the DNS host, as `TXT`/`CNAME` records with the values Brevo gives. Then add `MAIL_FROM` (`kontakt@awarerental.com` unless changed) as a sender, and create an API key under SMTP & API > API keys for `BREVO_API_KEY`. Swoosh sends through Brevo's API with `Req` (`config/prod.exs`); no SMTP settings are needed.
9. **Deploy.** The first start creates every table, Oban's included. The example data is never loaded on its own: `priv/repo/seeds.exs` refuses to run outside dev and test, and a release cannot run it anyway. To fill the map with the 64 example Properties (their 13 Owners, Units, availability and completion dates, and photos), open the application's terminal in Coolify and run `/app/bin/seed_example_properties`. It creates no sign-in, Inquiry or Space Request and sends no email, prints how many Properties and photos it added and how many Properties it filled in, and adds nothing when run again. Run again after a deploy, it fills in details (`priv/repo/seeds/details.exs`: address, description, distances, technical data) only where a Property has none stored, and gives back photos whose files were lost. The details come from brokers' listings and press; where nothing was published they are the developer's standard specification or estimates, as the file's header says. These are examples built from public offers with made-up tenants and availability, published under the Owners' real names. Their photos (`priv/repo/seeds/photos/`, listed with each one's source in `priv/repo/seeds/photos.exs`) were taken from the owners' sites, press articles and brokers' listings without a licence; the examples no photo was found for get a free-licence stock photo of another warehouse. Remove the examples, or replace the photos with ones the Owners provide, before real Tenants use the site.
10. **First Owner account.** Register at `https://awarerental.com/dla-wlascicieli`; the team inbox gets the registration email with the command. Open the application's terminal in Coolify and run it:

    ```sh
    /app/bin/approve_owner 'anna@firma.pl'
    ```

    It runs inside the running server (`bin/aware_rental rpc`), approves the account and emails a single-use set-password link on `https://awarerental.com`. It prints what it did; an unknown address fails with "Nie ma użytkownika…". The script lets through only the characters a registration email may have. When the server is not running, `bin/aware_rental eval 'AwareRental.Release.approve_owner("anna@firma.pl")'` does the same in a fresh VM.

### Every later deploy

- Pending migrations run on start, before the server takes traffic. To undo one by hand: `bin/aware_rental eval 'AwareRental.Release.rollback(AwareRental.Repo, VERSION)'`.
- Background jobs live in the database: a job cut off by a restart is picked up again by Oban's Lifeline (after 30 minutes) and retried; queued jobs wait for the new container. Oban runs inside the app; there is no extra process.
- Photos stay on the `/app/uploads` volume; assets are rebuilt and digested in the image.

### Still open before going live

- **Rate limiting:** none on the public forms (Inquiry, Space Request, registration), sign-in, password reset or the units API. The public forms send email to addresses a visitor types.
- **Photos:** stored as uploaded, with no resizing.
- **Fee model:** the pages still show the placeholder "[MODEL OPŁAT]"; other open decisions from the specification stand.
- **Backups:** schedule backups of the PostgreSQL database (Coolify's scheduled backups) and of the `/app/uploads` volume; neither is backed up by the app.
- **Example data:** never load it in production (see step 9); the demo sign-in must not exist there.

## Tests and checks

```sh
mix test                          # all tests (creates and migrates the test database)
mix test path/to/test.exs:LINE    # one test
mix precommit                     # compile with warnings as errors, unlock unused deps, format, test
```

## Docs

- [CONTEXT.md](CONTEXT.md): the domain language
- [ARCHITECTURE.md](ARCHITECTURE.md): how the app is built
- [docs/adr/](docs/adr/): architecture decisions
- [docs/api/](docs/api/): API documentation for Owners' systems (the Units endpoint)
- [docs/MEMORY.md](docs/MEMORY.md): decision log
- [docs/user-stories.md](docs/user-stories.md): the first version as user stories
- [.claude/README.md](.claude/README.md): the Claude workflow
