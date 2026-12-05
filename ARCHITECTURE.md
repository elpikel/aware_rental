# Architecture

A fresh Phoenix app: no domain code yet. This doc grows as code arrives (`/document` reconciles it).

## Stack

- Elixir `~> 1.17`, Phoenix 1.8, Phoenix LiveView 1.2, served by Bandit
- Ecto with PostgreSQL (`AwareRental.Repo`)
- Tailwind CSS v4 and esbuild for assets; heroicons through the `<.icon>` component
- Swoosh for email (`AwareRental.Mailer`), Req for HTTP requests
- No background jobs, no authentication, no external API clients yet

```mermaid
flowchart LR
  browser[Browser] --> endpoint[AwareRentalWeb.Endpoint]
  endpoint --> router[AwareRentalWeb.Router]
  router --> page[PageController :home]
  repo[AwareRental.Repo] --> db[(PostgreSQL)]
```

Nothing calls the Repo yet.

## Layout

| Path | Holds |
|---|---|
| `lib/aware_rental/` | Contexts and schemas (`AwareRental.*`); today only `Application`, `Repo`, `Mailer` |
| `lib/aware_rental_web/` | Router, controllers, components and layouts (`AwareRentalWeb.*`) |
| `priv/repo/migrations/` | Migrations (none yet); generate with `mix ecto.gen.migration` |
| `assets/` | `app.css` and `app.js`, the only two bundles |
| `test/` | Mirrors `lib/`; `test/support/` has `ConnCase` and `DataCase` |
| `docs/adr/` | Architecture decision records |

## Web

One router, `lib/aware_rental_web/router.ex`:

- `/` through `:browser` (session, CSRF, root layout): `PageController.home`, the generated landing page.
- `/dev/dashboard` and `/dev/mailbox`, dev only: LiveDashboard and the Swoosh mailbox preview.
- `:api` pipeline (JSON) is defined; no routes use it.

## Supervision tree

`AwareRental.Application` starts, in order: Telemetry, Repo, DNSCluster, PubSub, Endpoint.

## Where new code goes

- Domain logic: a context module under `lib/aware_rental/`, with its schemas beside it; the web layer calls contexts, never the Repo.
- Screens: LiveViews under `lib/aware_rental_web/live/`, routed in the `:browser` scope.
- Tests: the path conventions in `.claude/project.md`.
