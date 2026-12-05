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
- No background job queue and no external API client

## Setup and run

Needs Elixir, Erlang/OTP and a local PostgreSQL that accepts the `postgres`/`postgres` user from `config/dev.exs`.

```sh
mix setup        # deps, database, migrations, seeds, assets
mix phx.server   # http://localhost:4000
```

`mix setup` runs `priv/repo/seeds.exs`, which loads example Owners, Properties and Units and one demo sign-in to the Owner panel. Development only: the seeds refuse to run outside dev and test, and the demo account must never exist in production.

| Demo sign-in (`/logowanie`) | |
|---|---|
| Email | `panel@awarerental.example` |
| Password | `panel-demo-haslo-1` |

In development, sent emails are at <http://localhost:4000/dev/mailbox> and LiveDashboard at <http://localhost:4000/dev/dashboard>.

## Configuration

### Environment variables

All are read in `config/runtime.exs`. Dev and test need none of them.

| Variable | For | Without it |
|---|---|---|
| `DATABASE_URL` | Production database, e.g. `ecto://USER:PASS@HOST/DATABASE` | Prod fails to start |
| `SECRET_KEY_BASE` | Signing cookies and sessions | Prod fails to start |
| `PHX_HOST` | Public host in generated URLs: links in emails, canonical URLs, social-preview tags, `/sitemap.xml`, `/robots.txt` | `example.com` |
| `PORT` | HTTP port | `4000` |
| `PHX_SERVER` | Starts the endpoint in a release | The release serves nothing |
| `POOL_SIZE` | Database pool size | `10` |
| `ECTO_IPV6` | Connect to the database over IPv6 (`true` or `1`) | IPv4 |
| `DNS_CLUSTER_QUERY` | Node discovery for clustering | No clustering |
| `UPLOADS_DIR` | Directory where uploaded photos are stored and served from under `/uploads` | `priv/static/uploads` inside the release |

### Before going live

These are application config, not environment variables. The defaults are placeholders or development choices.

| Key | Default | Change because |
|---|---|---|
| `config :aware_rental, AwareRental.Mailer` | `Swoosh.Adapters.Local` | No production mail adapter is configured, and `config/prod.exs` turns Swoosh's local storage off. Configure a real adapter in `config/runtime.exs`, or no email is sent: set-password links, Inquiry notifications and replies all go by email |
| `config :aware_rental, :mail_from` | `kontakt@awarerental.example` | The sender address of every email |
| `config :aware_rental, :team_email` | `zespol@awarerental.example` | Where new Owner registrations and Call Requests are sent |
| `config :aware_rental, :map_style_url` | OpenFreeMap's `positron` style | Only if the tile source changes; the browser loads it directly |
| `config :aware_rental, :uploads_dir` (`UPLOADS_DIR`) | `priv/static/uploads` | Photos are on local disk: point it at storage that survives a deploy |
| `PHX_HOST` | `example.com` | Must be the real domain: it decides canonical URLs and the links in emails |

Other settings in `config/config.exs`: `:password_link_validity_hours` (24), `:availability_stale_after_days` (14) and the import reader limits under `config :aware_rental, AwareRental.Imports`.

## Operations

**Approving an Owner account.** There is no open sign-up (ADR-0002). An Owner registers at `/dla-wlascicieli`; the team gets an email at `:team_email` and, once the company is verified, approves the account:

```sh
mix aware_rental.approve_owner EMAIL
```

This marks the user approved and emails a single-use link to set a password. Run again for an approved user who has not set a password, it sends a fresh link.

- A release has no Mix, so this task cannot run there, and the app has no admin screen. Until one exists, a release needs another way to call `AwareRental.Accounts.approve_user/2`, which is what the task does.
- In development the task runs in its own VM, so with the local mail adapter its email does not appear in the running server's `/dev/mailbox`. Use the demo sign-in above, or call `AwareRental.Accounts.approve_user/2` inside an `iex -S mix phx.server` session.

**API Keys** are created, replaced and switched off by the Owner in the panel (`/panel/zrodla-danych`); see [docs/api/units.md](docs/api/units.md).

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
