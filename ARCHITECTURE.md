# Architecture

How AwareRental is built, for someone about to change it. It describes what exists; plans live in the ADRs and `docs/user-stories.md`. Domain words are those of [CONTEXT.md](CONTEXT.md).

## Overview

One Phoenix 1.8 application (`:aware_rental`), served by Bandit, with PostgreSQL through Ecto. Almost every screen is a LiveView. The interface is in Polish and its texts are written directly in the code.

- Tenants use the public pages without an account: the search with a map, the Property page with its Inquiry form, and the Space Request form.
- Owner Users sign in to the panel under `/panel`: occupancy and offers, Inquiries, Demand, missing rents, the Add a Property form and the data sources (file import and API key).
- An Owner's own system sends Unit changes to a small JSON API under `/api/v1`.
- Emails and Space Request matching run in Oban background jobs inside the app; there is no server-side call to an external HTTP service. Email goes out through Swoosh; photos are stored on local disk; map tiles are fetched by the browser.

```mermaid
flowchart LR
  browser(["Browser"])
  ownersys(["Owner's system"])
  team(["AwareRental team, shell"])

  subgraph web["Entry points: AwareRentalWeb"]
    public["Public LiveViews<br/>search, Property page, Space Request,<br/>for owners, sign-in, password"]
    panel["Panel LiveViews and CSV exports<br/>/panel"]
    api["Api.V1.UnitController<br/>POST /api/v1/units"]
    seo["SitemapController, RobotsController"]
    uploads["Plugs.Uploads<br/>GET /uploads"]
    task["mix aware_rental.approve_owner"]
  end

  subgraph ctx["Contexts: AwareRental"]
    Properties
    Inquiries
    SpaceRequests
    Accounts
    Imports
    ApiKeys
    Storage
    Mailer
  end

  subgraph pg["PostgreSQL"]
    t_prop[("properties, units,<br/>property_photos")]
    t_inq[("inquiries,<br/>inquiry_messages")]
    t_sr[("space_requests")]
    t_acc[("owners, users,<br/>users_tokens, call_requests")]
    t_imp[("imports")]
    t_key[("api_keys")]
  end

  disk[/"Local disk: uploads_dir"/]
  mail[/"Swoosh mail adapter"/]
  tiles[/"OpenFreeMap tiles"/]

  browser --> public
  browser --> panel
  browser --> uploads
  browser -. MapLibre GL .-> tiles
  ownersys --> api
  team --> task

  public --> Properties
  public --> Inquiries
  public --> SpaceRequests
  public --> Accounts
  panel --> Properties
  panel --> Inquiries
  panel --> SpaceRequests
  panel --> Accounts
  panel --> Imports
  panel --> ApiKeys
  api --> ApiKeys
  api --> Imports
  seo --> Properties
  task --> Accounts

  SpaceRequests --> Inquiries
  Inquiries --> Properties
  Inquiries --> Accounts
  Imports --> Properties
  Properties --> Storage

  Properties --> t_prop
  Inquiries --> t_inq
  SpaceRequests --> t_sr
  Accounts --> t_acc
  Imports --> t_imp
  ApiKeys --> t_key

  Storage --> disk
  uploads --> disk
  Accounts --> Mailer
  Inquiries --> Mailer
  SpaceRequests --> Mailer
  Mailer --> mail
```

### Layout

| Path | Holds |
|---|---|
| `lib/aware_rental/` | Contexts (`AwareRental.*`), each with its schemas in a folder of the same name |
| `lib/aware_rental/workers/` | Oban workers (`AwareRental.Workers.*`), one per file |
| `lib/aware_rental_web/` | Router, endpoint, plugs, controllers, LiveViews (`live/`, panel pages in `live/panel/`), components |
| `lib/mix/tasks/` | `mix aware_rental.approve_owner` |
| `lib/aware_rental/release.ex`, `rel/overlays/bin/` | Release tasks (`migrate/0`, `rollback/2`, `approve_owner/1`, `seed_example_properties/0`) and the release scripts `server`, `migrate`, `approve_owner`, `seed_example_properties` |
| `priv/repo/migrations/` | Migrations; generate with `mix ecto.gen.migration` |
| `priv/repo/seeds.exs`, `priv/repo/seeds/` | Example data for dev and test only |
| `lib/aware_rental/example_properties.ex` | Loads the example Owners, Properties, Units, their dates, their details (`details.exs`, written only where a field is empty) and their photos (`photos.exs`, files in `photos/`) from `priv/repo/seeds/`; used by the seeds and by `bin/seed_example_properties` |
| `assets/` | `js/app.js`, `js/hooks/`, `css/app.css`, `css/tokens.css`, `vendor/` |
| `test/` | Mirrors `lib/`; fixtures in `test/support/fixtures/`; conventions in `.claude/project.md` |
| `docs/` | ADRs (`adr/`), API docs for Owners' systems (`api/`), decision log, user stories |

### Supervision tree

`AwareRental.Application` starts, in order: `AwareRentalWeb.Telemetry`, `AwareRental.Repo`, `Oban` (config `config :aware_rental, Oban`), `DNSCluster`, `Phoenix.PubSub` (`AwareRental.PubSub`), the `Task.Supervisor` `AwareRental.Imports.ReaderSupervisor` (`max_children: 4`), `AwareRentalWeb.Endpoint`.

## Contexts

The web layer calls contexts and never the Repo. Functions that act for a signed-in Owner User or an API key take an `%AwareRental.Accounts.Scope{user, owner}` as their first argument and query only that Owner's rows; an id that is unknown, malformed or another Owner's raises `Ecto.NoResultsError`, which the web layer answers as not found.

| Context | Owns | Public entry points | Calls |
|---|---|---|---|
| `AwareRental.Properties` | `Property` (`properties`), `Unit` (`units`), `Photo` (`property_photos`); the search `Filter` (embedded); the `Rate` and `Month` Ecto types | Search: `list_properties/2`, `get_property!/1`, `record_view/1`, `list_sitemap_entries/1`. Owner's panel: `list_owner_properties/1`, `list_owner_offers/2`, `owner_summary/1`, `confirm_availability/3`, `set_completion_date/3`, `set_base_rent/3`. Drafts and publishing: `save_draft/2`, `update_property/3`, `publish_property/3`, `delete_draft/2`. Units: `create_unit/3`, `update_unit/3`, `delete_unit/2`, `import_units/3`. Photos: `add_photo/3`, `move_photo/3`, `delete_photo/2`. Matching: `best_matches_for/1` | `Storage` |
| `AwareRental.Inquiries` | `Inquiry` (`inquiries`), `Message` (`inquiry_messages`) | Tenant: `prefilled_inquiry/2`, `create_inquiry/3`. Matching: `create_for_space_request/2`. Owner's panel: `list_owner_inquiries/2`, `get_owner_inquiry!/2`, `reply/3`, `propose_visit/2`, `set_status/3`, `owner_counts/1`, `list_owner_matched_requests/2`. Jobs: `deliver_email/1` | `Properties`, `Accounts`, `Mailer`; enqueues `Workers.DeliverInquiryEmail` |
| `AwareRental.SpaceRequests` | `SpaceRequest` (`space_requests`) | `from_filter/1`, `create_space_request/2`, `demand_summary/2`. Jobs: `get_space_request/1`, `deliver_copy/1` | `Mailer`; enqueues `Workers.DeliverSpaceRequestCopy` and `Workers.MatchSpaceRequest` (which calls `Inquiries`) |
| `AwareRental.Accounts` | `User` (`users`), `UserToken` (`users_tokens`), `CallRequest` (`call_requests`); `OwnerRegistration` (embedded form); `Scope` (struct). It also inserts the `Owner` row at registration | Registration: `register_owner_user/1`, `create_call_request/1`. Approval: `approve_user/2`. Sign-in: `get_user_by_email_and_password/2`, session token functions. Password links: `request_password_reset/2`, `get_user_by_set_password_token/1`, `set_user_password/2`. Owner users: `list_owner_user_ids/1`, `get_owner_user_email/2`. Jobs: `deliver_team_email/1` | `Mailer`; enqueues `Workers.DeliverTeamEmail` |
| `AwareRental.Imports` | `Import` (`imports`); `Columns` and `Row` (parsing) | `read_file/1`, `preview/3`, `apply/4` (file), `apply_units/2` (API), `list_imports/1` | `Properties`, `CSV`, `Xlsx` |
| `AwareRental.ApiKeys` | `ApiKey` (`api_keys`) | `create_key/1`, `revoke_key/1`, `active_key/1`, `authenticate/1` | none |
| `AwareRental.Storage` | Photo files on disk | `store/2`, `delete/1`, `url/1` | none |

`AwareRental.Owners.Owner` (`owners`) is a schema with no context module of its own: a row holds the Owner's name, is created by `Accounts.register_owner_user/1` and is referenced by Properties, users, imports and API keys.

Notes on behaviour that crosses contexts:

- **Units and a Property's figures.** Every Unit write goes through `Properties` in a transaction that locks the Property and recalculates its `available_area_m2` and `smallest_unit_m2` from its available Units. The search reads those plain columns.
- **Drafts.** A Property without `published_at` is a Draft: only `name` is required, and it is invisible to every public query. Publishing requires name, town, Voivodeship, status, total area and a map position; a database check constraint (`properties_published_complete`) enforces the same.
- **Space Request matching.** `SpaceRequests.create_space_request/2` stores the request and, in the same transaction, enqueues the Tenant's copy and a `Workers.MatchSpaceRequest` job. The job calls `Inquiries.create_for_space_request/2`, which asks `Properties.best_matches_for/1` for one published Property per Owner (the smallest with enough area, in the request's Voivodeship or anywhere for a nationwide request) and inserts one Inquiry of kind `space_request` on each, skipping Owners already matched for that request, with its Owner notification jobs. A matching failure is logged and retried by the job; it never undoes the stored request.
- **Imports and the Units API share one planner.** `Imports` turns file rows or API units into a plan (Units to add, Units to change, row errors) against the Owner's Properties, matched by Property name and Unit label, and applies it through `Properties.import_units/3`. An applied plan is recorded as one `imports` row.
- **Hidden company.** When a Tenant hides the company, `Inquiry.tenant_label/1` and `Inquiry.tenant_contact/1` give the Owner "Firma ukryta" and no name or email, in the list, the detail, the export and the notification email.

Shared helper modules, with no tables: `Voivodeships` (the 16 Voivodeships), `MoveIn` (move-in options), `Validations` (changeset checks and Polish messages), `Measures` (Polish number, area and money formatting), `NumberInput` (decimal parsing with a comma), `CSV` (encode and decode), `Xlsx` (reads `.xlsx` with `:zip` and `:xmerl`, with size limits), `Sheet` (row, column and cell limits for both formats), `Mailer`, `EmailLayout` (the one HTML layout every email is rendered through, in HEEx so values are escaped; each email also keeps a plain-text body).

## Web

One router, `lib/aware_rental_web/router.ex`. `.claude/project.md` lists every route, its query parameters and the test conventions; this section gives the shape.

### Scopes

| Scope | Pipelines | Serves |
|---|---|---|
| `/sitemap.xml`, `/robots.txt` | none | `SitemapController`, `RobotsController`: generated on each request, with the host from the endpoint's URL |
| `/` | `:browser` | `live_session :public`: `SearchLive` (`/` and `/magazyny/:voivodeship`), `PropertyLive` (`/nieruchomosci/:slug`, behind `:canonical_property_path`), `SpaceRequestLive` (`/zapotrzebowanie`), `ForOwnersLive` (`/dla-wlascicieli`), `UserLive.Login` (`/logowanie`), `UserLive.ForgotPassword` (`/haslo/nowe`), `UserLive.SetPassword` (`/haslo/:token`). Controller routes: `POST /logowanie`, `DELETE /wyloguj` (`UserSessionController`) |
| `/panel` | `:browser`, `:require_authenticated_user`, `:noindex` | `live_session :owner_panel`: `Panel.OverviewLive` (`/panel`), `Panel.InquiriesLive` (`/zapytania`), `Panel.DemandLive` (`/popyt`), `Panel.RentsLive` (`/stawki`), `Panel.PropertyFormLive` (`/nieruchomosci/nowa`, `/nieruchomosci/:id/edytuj`), `Panel.DataSourcesLive` (`/zrodla-danych`). CSV controllers: `/oferty.csv`, `/zapytania.csv`, `/zrodla-danych/szablon.csv` |
| `/api/v1` | `:api`, `:api_key` | `Api.V1.UnitController.create/2` (`POST /units`), documented for clients in [docs/api/units.md](docs/api/units.md) |
| `/dev` | `:browser` | LiveDashboard and the Swoosh mailbox; compiled only where `:dev_routes` is set (dev) |

`/uploads/*` is not a route: the endpoint plug `AwareRentalWeb.Plugs.Uploads` serves stored photos from `:uploads_dir` before the router runs.

### Pipelines and plugs

| Name | Does |
|---|---|
| `:browser` | HTML, session, live flash, root layout, CSRF protection, secure headers, and `fetch_current_scope_for_user`, which assigns `@current_scope` (a `%Scope{}` or `nil`) from the session token |
| `:require_authenticated_user` | Plug from `AwareRentalWeb.UserAuth`: without a signed-in user, redirects to `/logowanie` and remembers the address of a GET |
| `:noindex` | `Plugs.NoIndex`: `x-robots-tag: noindex` |
| `:canonical_property_path` | `Plugs.CanonicalPropertyPath`: answers 301 to the current slug when a Property page is opened by a bare id or a stale slug |
| `:api` | Accepts JSON, adds `noindex`, and `Plugs.RequireJsonBody` answers 415 to a POST, PUT or PATCH whose body is not `application/json` |
| `:api_key` | `AwareRentalWeb.ApiAuth`: reads `Authorization: Bearer <key>`, resolves it through `ApiKeys.authenticate/1` and assigns an Owner-only `@current_scope` (`user: nil`); every failure is the same 401 |

Before any of these, the endpoint answers `GET /up` with `200 ok` (`Plugs.HealthCheck`, the hosting platform's health check; no session, router or database), then serves `/uploads/` (`Plugs.Uploads`) and static files. The endpoint caps JSON bodies at 2 MB and renders errors under `/api/` as JSON (`AwareRentalWeb.ErrorJSON`, shape `{"error": {"code", "message"}}`). Browser errors use the Polish 404 and 500 pages of `AwareRentalWeb.ErrorHTML`. An address that names nothing (such as an unknown Voivodeship) raises `AwareRentalWeb.NotFoundError`.

### Authentication and access rules

- **Public pages** need no account. `live_session :public` mounts `@current_scope` (`on_mount {UserAuth, :mount_current_scope}`) only so the header can show the panel link.
- **Sign-in** is work email and password (ADR-0002). The `UserLive.Login` form posts to `UserSessionController.create/2`, which stores a session token in `users_tokens` and in the cookie session. A session token is valid for 14 days and is reissued after 7. A wrong password, an unknown email and an unapproved account get the same answer.
- **Approval.** `ForOwnersLive` registers an Owner and an unapproved user and emails the team. `mix aware_rental.approve_owner EMAIL` (in a release `bin/approve_owner EMAIL`, both through `AwareRental.Release.run_owner_approval/1`) sets `approved_at` and emails a set-password link. The team's registration email shows the command from `config :aware_rental, :approve_owner_command`, with the address in single quotes; registration only accepts emails of letters, digits and `. _ % + -`, so the quoted address cannot break out of the shell command. Only approved users can sign in, and the session lookup checks approval on every request.
- **Password links** (`/haslo/:token`) come from approval and from `/haslo/nowe`. Only a hash of the token is stored; a link expires after `:password_link_validity_hours` (24) and setting a password deletes all of the user's tokens and disconnects their live sessions.
- **Panel.** Every `/panel` route passes `:require_authenticated_user`, and `live_session :owner_panel` repeats the check on mount (`on_mount {UserAuth, :require_authenticated}`). Panel LiveViews and CSV controllers pass `@current_scope` to the contexts, which return only that Owner's Properties, Units, photos, Inquiries, imports and API key.
- **API.** `/api/v1` requires a valid, unrevoked API key and acts only for that key's Owner. Only the SHA-256 hash of a key is stored; an Owner has at most one active key.
- **Search engines.** Each public LiveView assigns an `%AwareRentalWeb.SEO{}` (title, description, canonical path, robots rule, social image, JSON-LD) with `SEO.put/2`; the root layout renders it through `Layouts.seo_tags/1`. The Property page's comes from `AwareRentalWeb.SEO.PropertyPage`. The panel, sign-in and password pages are `noindex`.

## Background work

### Background jobs

Emails and Space Request matching run in Oban jobs inside the app (Postgres table `oban_jobs`, no extra process to start), so forms answer at once and a failed email retries on its own. Queues: `mailers` (5 at once) and `matching` (2). The Pruner plugin deletes finished jobs after 7 days. The Lifeline plugin puts a job stuck in `executing` for 30 minutes (its node was killed or a deploy outlasted the shutdown grace period) back in the queue, so a rescued email may be delivered twice. Tests use `testing: :manual`: jobs are only inserted, and tests run them with `Oban.Testing` (`perform_job/2`, `assert_enqueued/1`) or `Oban.drain_queue/1`.

| Worker | Queue | Args | Does |
|---|---|---|---|
| `Workers.DeliverInquiryEmail` | `mailers` | `inquiry_id`, `email` (`tenant_confirmation`, `owner_notification` with `user_id` and `panel_url`, `reply` with `message_id`) | `Inquiries.deliver_email/1`: loads the Inquiry and builds the email with `Inquiries.Notifier`, so the hidden company stays hidden |
| `Workers.DeliverTeamEmail` | `mailers` | `email` (`owner_registration` with `user_id`, `call_request` with `call_request_id`) | `Accounts.deliver_team_email/1` through `Accounts.TeamNotifier` |
| `Workers.DeliverSpaceRequestCopy` | `mailers` | `space_request_id` | `SpaceRequests.deliver_copy/1` |
| `Workers.MatchSpaceRequest` | `matching` | `space_request_id`, `panel_url` | Matches the Space Request and enqueues the Owner notifications; running it again gives no Owner a second Inquiry for the same Space Request |

- One job per email, so a failed delivery retries alone. Every job has `max_attempts: 5` and is unique on its args for 5 minutes. A record deleted meanwhile, or a confirmation job for an Inquiry that is not from the form, cancels the job, and so do unknown or incomplete args; a delivery or matching error is logged and returned through `AwareRental.JobResult`, so Oban retries it. `AwareRental.Jobs.insert_each/1` inserts a list of jobs one by one (uniqueness needs `Oban.insert/1`).
- Jobs are inserted in the transaction that creates the record: there is no stored Inquiry without its jobs and no job for a rolled-back one.
- Args hold ids and fixed strings only, never email bodies, addresses, names or tokens; the email is built from the records at delivery time. The one URL, `panel_url`, is the panel address the web layer builds from the endpoint (`url(~p"/panel/zapytania")`) and passes in, as it passes the set-password link function to `Accounts`: absolute URLs come only from the endpoint's config, which the domain does not read.
- **Stays inline:** the set-password email (approval and reset). Its link carries a secret token, which must not sit in a job row; `approve_user/2` still reports an undelivered link and the Mix task asks to run it again.

### The supervised import reader

`Imports.read_file/1` reads an uploaded CSV or `.xlsx` file in a separate process started under `AwareRental.Imports.ReaderSupervisor`, because a spreadsheet can be crafted to exhaust memory. The reader is killed above a heap limit or after a time limit (`config :aware_rental, AwareRental.Imports`: `reader_max_heap_bytes` 256 MB, `reader_timeout_ms` 15 s), and the caller waits for its answer. At most four files are read at once; a fifth upload is told to try again.

## Data

PostgreSQL through `AwareRental.Repo`. No table prefixes, no views, no external or read-only tables.

| Table | Owner | Holds |
|---|---|---|
| `owners` | schema `Owners.Owner`; written by `Accounts` | An Owner: its name |
| `users` | `Accounts` | Owner Users: email, name, phone, password hash, `approved_at`, `owner_id` |
| `users_tokens` | `Accounts` | Session tokens and hashed set-password tokens |
| `call_requests` | `Accounts` | Call Requests from the For owners page |
| `properties` | `Properties` | Properties and Drafts (`published_at` is null for a Draft); `voivodeship` and `status` are enum strings; `availability_confirmed_on`, `views_count` |
| `units` | `Properties` | Units of a Property: label (unique within a Property when given), area, status, tenant name, lease end (a month), position |
| `property_photos` | `Properties` | One row per stored photo: `storage_key`, content type, position |
| `inquiries` | `Inquiries` | Inquiries: Property, kind, status, the Tenant's contact data, optional `space_request_id` (unique per Space Request and Property) |
| `inquiry_messages` | `Inquiries` | The messages of an Inquiry: author (`tenant` or `owner`), the writing user, body |
| `space_requests` | `SpaceRequests` | Space Requests: the space needed and the Tenant's contact data; `voivodeship` null means all of Poland |
| `imports` | `Imports` | Import history: Owner, source (`file` or `api`), file name, counts of Units added and changed and rows with errors |
| `oban_jobs` | Oban (`Workers.*`) | Background jobs: worker, queue, args (ids only), state, attempts, errors; finished jobs pruned after 7 days |
| `api_keys` | `ApiKeys` | API Keys: Owner, token hash, shown prefix, `last_used_at`, `revoked_at` (one unrevoked key per Owner) |

Voivodeships are code, not a table: `AwareRental.Voivodeships` lists the 16 and schemas use them as `Ecto.Enum` values (ADR-0001, `docs/MEMORY.md`).

`mix ecto.setup` runs `priv/repo/seeds.exs`, which refuses to run unless `config :aware_rental, :seed_examples` is true (set only in `config/dev.exs` and `config/test.exs`). Its Properties part lives in `AwareRental.ExampleProperties`, which a release can run by hand (`bin/seed_example_properties`); the demo sign-in and the example conversations stay in the script, so they cannot reach production.

## External services

No context defines a behaviour for an external service and the tests use no mocking library.

| Service | Seam | Dev | Test | Production |
|---|---|---|---|---|
| Map tiles (OpenFreeMap) | None on the server. The LiveViews read `config :aware_rental, :map_style_url` and put it on the map element (`data-style-url`); the browser's MapLibre GL fetches the style and tiles. The root layout adds a `preconnect` to that origin on pages with a map | Real tiles | Nothing is fetched; tests assert the attribute | The same default URL unless changed |
| Email | `AwareRental.Mailer` (Swoosh). Emails are built in `Accounts.UserNotifier`, `Accounts.TeamNotifier`, `Inquiries.Notifier` and `SpaceRequests.Notifier`; the sender is `:mail_from`, team emails go to `:team_email` | `Swoosh.Adapters.Local`, read at `/dev/mailbox` | `Swoosh.Adapters.Test` | Brevo (`Swoosh.Adapters.Brevo`, `BREVO_API_KEY`) through Swoosh's `Req` API client; `MAIL_FROM` and `TEAM_EMAIL` from the environment (`config/runtime.exs`) |
| File storage | `AwareRental.Storage` (`store/2`, `delete/1`, `url/1`): local disk under `:uploads_dir`, keys like `properties/<property id>/<random>.jpg`. `Plugs.Uploads` serves them at `/uploads/` with `nosniff` and a one-year immutable cache | `priv/static/uploads` (git-ignored) | A temporary directory unique per run, removed after the suite | `UPLOADS_DIR`: `/app/uploads` in the Docker image, a volume that must be persistent storage |

Emails sent: a set-password link to an Owner User; a new registration and a Call Request to the team; for an Inquiry, a confirmation to the Tenant (copy to the Tenant Advisor), a notification to each approved Owner User of the Property's Owner, and each Owner reply to the Tenant (copy to the Tenant Advisor, reply-to the writing user); a copy of a Space Request to the Tenant.

Req is Swoosh's API client in production (the Brevo API); no application code makes an HTTP request itself.

## Frontend

- **Bundles.** Only `assets/js/app.js` and `assets/css/app.css`. esbuild builds ES modules with code splitting; Tailwind CSS v4 is configured in `app.css` (no `tailwind.config.js`).
- **Hooks** (`assets/js/hooks/`), registered in `app.js` next to the colocated hooks import:

  | Hook | Used by | Events |
  |---|---|---|
  | `PropertyMap` | `SearchLive`, `PropertyLive` | Receives `properties_changed` and `property_selected`; pushes `select_property` |
  | `LocationPicker` | `Panel.PropertyFormLive` | Receives `location_set`; pushes `location_picked` |
  | `FilterBar` (`filter_bar.js`) | The Search's list header | Pins the header and shrinks it to a slim bar once the list is scrolled; handles `filters_changed` from the server by returning the list to the top. State is kept in the hook and re-applied after every patch |

  Both map elements carry `phx-update="ignore"` and the style URL in `data-style-url`.
- **MapLibre GL** is vendored (`assets/vendor/maplibre-gl.js`, with its CSS imported into `app.css`). It is about a megabyte, so `hooks/maplibre.js` loads it with a dynamic `import()` the first time a map hook mounts; esbuild puts it in its own chunk.
- **Design tokens.** `assets/css/tokens.css` defines every colour and the font family as Tailwind theme variables (`bg-ink`, `text-brand-strong`, `var(--color-ink)`). The map hooks repeat a few of these colours as literals, because MapLibre paint properties need literal values; change them together.
- **Components.** Hand-written Tailwind on the tokens; daisyUI is not used. `Layouts.app/1` wraps public pages and `Layouts.panel/1` wraps panel pages; shared pieces live in `FormComponents`, `PropertyComponents`, `DemandComponents`, `AccountComponents` and `CoreComponents` (flash, `<.icon>` for heroicons).
- **Font.** Plus Jakarta Sans, self-hosted from `priv/static/fonts/`.

## Deployment

A Docker release image (`Dockerfile`, after the owner's other app dirmoon) runs on Coolify: the builder stage compiles, runs `mix assets.deploy` (Tailwind, esbuild with code splitting, `phx.digest`; the MapLibre chunk and the shared chunk keep esbuild's content-hashed names and are imported by those names) and `mix release`; the runner stage is Debian slim with the release under `/app`, user `nobody`. The container runs `bin/migrate` then `bin/server`, serving plain HTTP on 4000. The proxy terminates HTTPS; `force_ssl` (`config/prod.exs`) redirects by `X-Forwarded-Proto` and sends HSTS, except for `/up` and localhost. The proxy also redirects `www.awarerental.com` to `awarerental.com`; LiveView's `check_origin` accepts both. Uploaded photos live on the `/app/uploads` volume (`UPLOADS_DIR`). Oban runs inside the app (no separate worker); its Lifeline rescues jobs cut off by a restart. Production refuses to start without `DATABASE_URL`, `SECRET_KEY_BASE`, `BREVO_API_KEY` and `TEAM_EMAIL`. Dev routes (LiveDashboard, the mailbox), the demo sign-in and the example conversations exist only in dev and test; the example Properties load in production only when someone runs `bin/seed_example_properties`. Step by step: README, Deploy.

## Decisions

- [ADR-0001](docs/adr/0001-voivodeships-instead-of-regional-markets.md): Properties are located by Voivodeship, not by the specification's regional markets. Shapes `Voivodeships`, the search filter, Space Requests and Demand.
- [ADR-0002](docs/adr/0002-owner-accounts-approved-by-hand.md): Owner accounts are approved by hand and sign in with a password. Shapes `Accounts`, `UserAuth` and the approval Mix task.
- [docs/MEMORY.md](docs/MEMORY.md): the dated decision log, including the map and tile choice, Unit figure recalculation, the shared import planner and reader limits, the push-only Units API, Space Request matching and the hidden company.

## Where new code goes

- Domain logic: a context module under `lib/aware_rental/`, with its schemas beside it. Owner-facing functions take a `%Scope{}`.
- Screens: LiveViews under `lib/aware_rental_web/live/`, in the `live_session` that matches their access (`:public` or `:owner_panel`).
- Tests: the path conventions and fixtures in `.claude/project.md`.
