# 🔧 Project settings for the Claude kit

The kit's commands, agents and skills are generic Elixir/Phoenix. Everything specific to this repo lives here. Edit by hand when a fact changes.

## App

| Setting | Value |
|---|---|
| Name | AwareRental: a Polish platform where companies looking for warehouse or production space find it on a map and write directly to the Property's Owner |
| Stage | new (no domain code yet) |
| OTP app | `:aware_rental` |
| Context root | `lib/aware_rental/` (`AwareRental.*`) |
| Web root | `lib/aware_rental_web/` (`AwareRentalWeb.*`) |
| Repo | `AwareRental.Repo` |

## Git and tracking

| Setting | Value |
|---|---|
| Trunk branch | `main` |
| Work on trunk | Allowed: `/implement` runs on the trunk |
| Issue tracker | None: tasks are local, in `.claude/work/<slug>/` |
| Slug | short kebab-case name, e.g. `member-prices` |
| Commit reference | None |

## Databases

| Setting | Value |
|---|---|
| Dev DB (never migrate or roll back) | `aware_rental_dev` |
| Test DB (`mix test` migrates it) | `aware_rental_test` |
| Table prefixes (by owner) | None yet |

## Tooling

Detected from `mix.exs` and `test/`. A tool marked "none" is never run or required by the agents.

| Tool | Value |
|---|---|
| Formatter | `mix format` (with `Phoenix.LiveView.HTMLFormatter`; no Styler) |
| Linter | none |
| Background jobs | none |
| Test data | none yet |
| External API mocks | none |
| API spec | none |
| Web UI | controllers + HEEx today (one generated page); LiveView is installed, no LiveViews yet |

## Tests

| Setting | Value |
|---|---|
| Endpoint test case | `AwareRentalWeb.ConnCase` |
| Data test case | `AwareRental.DataCase` |
| Endpoint test file | `test/aware_rental_web/controllers/<controller>/<action>_test.exs`, module `AwareRentalWeb.Controllers.<Controller>.<Action>Test` |
| LiveView test file | `test/aware_rental_web/live/<live_view>_test.exs` |
| Module test file | `test/aware_rental/…` mirroring `lib/aware_rental/…` |
| Test-data rules | none |
| Known flaky | none |

## Web

| Setting | Value |
|---|---|
| Router | `lib/aware_rental_web/router.ex` |
| Path prefixes | `/` (browser); `/dev` (LiveDashboard and Swoosh mailbox, dev only) |
| Pipelines (reviewer checks placement) | `:browser` (HTML, session, live flash, root layout, CSRF, secure headers), `:api` (JSON, no auth; no routes use it yet) |
| API docs for clients | none (no external API clients) |

## Access rules (reviewer fails on any leak)

None yet: no authentication.

## Style overrides

The builder and reviewer enforce the kit's default Elixir style (`.claude/agents/builder.md`). List any default this repo turns off or changes; leave "none" to keep them all.

- none

## Docs

| Doc | Path |
|---|---|
| Domain language | `CONTEXT.md` |
| ADRs | `docs/adr/` |
| Architecture | `ARCHITECTURE.md` |
| Decision log | `docs/MEMORY.md` |
