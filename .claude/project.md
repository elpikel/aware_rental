# 🔧 Project settings for the Claude kit

The kit's commands, agents and skills are generic Elixir/Phoenix. Everything specific to this repo lives here. Edit by hand when a fact changes.

## App

| Setting | Value |
|---|---|
| Name | AwareRental: a Polish platform where companies looking for warehouse or production space find it on a map and write directly to the Property's Owner |
| Stage | ongoing |
| OTP app | `:aware_rental` |
| Context root | `lib/aware_rental/` (`AwareRental.*`) |
| Web root | `lib/aware_rental_web/` (`AwareRentalWeb.*`) |
| Repo | `AwareRental.Repo` |
| Production | Docker release (`Dockerfile`, `rel/overlays/bin/`, `AwareRental.Release`) on Coolify at `https://awarerental.com`; env vars in `.env.example`; steps in README "Deploy" |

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
| Background jobs | Oban (`config :aware_rental, Oban`; queues `mailers`, `matching`; Pruner keeps finished jobs 7 days, Lifeline rescues jobs stuck executing after 30 minutes). Workers in `lib/aware_rental/workers/` (`AwareRental.Workers.*`), one per file, each with a `job/1` builder; shared helpers `AwareRental.Jobs` (insert a list of jobs) and `AwareRental.JobResult` (maps a result to the job's return, logs failures); args hold ids and fixed strings only. Tests: `testing: :manual`, `use Oban.Testing, repo: AwareRental.Repo`; assert jobs with `assert_enqueued/1`/`all_enqueued/1`, run one with `perform_job/2`, or deliver everything queued with `Oban.drain_queue(queue: :matching)` then `Oban.drain_queue(queue: :mailers)`; a delivery failure is simulated by switching `AwareRental.Mailer` to `AwareRental.FailingMailAdapter` (`test/support/failing_mail_adapter.ex`) in a non-async module |
| Test data | fixtures in `test/support/fixtures/`: `AwareRental.PropertiesFixtures`: `owner_fixture/1`, `property_fixture/1` (a PUBLISHED Property through `Properties.create_published_property/2`; attrs map; `:owner` struct and `:voivodeship` slug atom such as `:mazowieckie` override the defaults), `draft_property_fixture/1` (an unpublished draft through `Properties.save_draft/2`; only a name by default; `:owner` overrides), `unit_fixture/1` (`:property` struct overrides; created through `Properties.create_unit/3`, so the Property's figures are recalculated); `AwareRental.AccountsFixtures`: `user_fixture/1` (an Owner and an approved user with `valid_user_password/0`; `:owner`, `:password` and user fields override), `unapproved_user_fixture/1`, `scope_fixture/1` (an approved user's `%Scope{}`; same attrs as `user_fixture/1`), `unique_user_email/0`, `set_password_token_fixture/1` (a raw set-password token), `age_user_tokens/2` (backdates a user's tokens by hours), `user_token_count/1`; `AwareRental.InquiriesFixtures`: `inquiry_fixture/2` (an Inquiry on a Property with a given status), `valid_inquiry_attrs/1` (string keys; `"message"` adds the opening message), `panel_options/0` (the `%{panel_url: …}` the Inquiry and Space Request create functions take); `AwareRental.SpaceRequestsFixtures`: `valid_space_request_attrs/1`; `AwareRental.PhotoFixtures`: `jpeg_file_fixture/2`, `png_file_fixture/2`, `text_file_fixture/2`, `jpeg_file_of_size_fixture/2` (write a file into a directory, usually the test's `@tag :tmp_dir`; JPEG/PNG are a signature plus padding, enough because only the header is checked); `AwareRental.XlsxFixtures`: builds real `.xlsx` bytes in memory with `:zip` from handwritten XML: `rows_xlsx_binary/1` (rows of strings as shared strings, numbers as numbers), `sheet_xml/1`, `shared_strings_xml/1`, `workbook_entries/2` (entry name => XML map; change or drop entries to build hostile files), `xlsx_binary/1`, `styles_xml/1` (a `styles.xml` from cell format number format ids and custom format codes, for date-formatted cells), `write_file/3`; API keys through `AwareRental.ApiKeys.create_key(Scope.for_owner(owner))` (returns the token once); `AwareRentalWeb.ConnCase.log_in_user/2` puts a session token in the conn; Mix task tests live in `test/mix/tasks/`; no ExMachina |
| External API mocks | none |
| API spec | none |
| Web UI | LiveView (public pages in `live_session :public`, the Owner panel in `live_session :owner_panel`) |

## Tests

| Setting | Value |
|---|---|
| Endpoint test case | `AwareRentalWeb.ConnCase` |
| Data test case | `AwareRental.DataCase` |
| Endpoint test file | `test/aware_rental_web/controllers/<controller>/<action>_test.exs`, module `AwareRentalWeb.Controllers.<Controller>.<Action>Test` (namespaced controllers nest: `controllers/panel/offers_export/show_test.exs`, `AwareRentalWeb.Controllers.Panel.OffersExport.ShowTest`) |
| LiveView test file | `test/aware_rental_web/live/<live_view>_test.exs` (panel pages under `test/aware_rental_web/live/panel/`, e.g. `overview_live_test.exs`, `rents_live_test.exs`) |
| Module test file | `test/aware_rental/…` mirroring `lib/aware_rental/…` |
| Test-data rules | Uploaded photos go to `config :aware_rental, :uploads_dir` (set in `config/runtime.exs` for dev and prod, `UPLOADS_DIR` in prod), which `config/test.exs` points at a directory under `System.tmp_dir!()` unique per run and `test_helper.exs` removes after the suite; source files for uploads are written with `@tag :tmp_dir`. Never write to `priv/static/uploads` in tests. |
| Known flaky | none |

## Web

| Setting | Value |
|---|---|
| Router | `lib/aware_rental_web/router.ex` |
| Path prefixes | `/up` (health check: `AwareRentalWeb.Plugs.HealthCheck` in the endpoint answers `GET /up` with `200 ok` before Uploads, static files and the router; excluded from the HTTPS redirect), `/sitemap.xml` (`AwareRentalWeb.SitemapController.show/2`: public pages, the 16 Voivodeship landing pages and published Properties' slugged addresses through `Properties.list_sitemap_entries/1`) and `/robots.txt` (`AwareRentalWeb.RobotsController.show/2`, dynamic; not a static file), both outside any pipeline; `/` (browser, public, `live_session :public` with `on_mount {UserAuth, :mount_current_scope}`: `/` search (`SearchLive`, `:index`), `/magazyny/:voivodeship` Voivodeship landing page (`SearchLive`, `:voivodeship`; hyphenated segment through `Voivodeships.path_slug/1` and `from_path_slug/1`, unknown → 404 via `AwareRentalWeb.NotFoundError`), `/nieruchomosci/:slug` Property page (slug `"{id}-{name}"` from `Property.slug/1`; behind the `:canonical_property_path` pipeline, `AwareRentalWeb.Plugs.CanonicalPropertyPath` answers 301 to the current slug for a bare id or stale slug; every link is built with `PropertyComponents.property_path/2`), `/zapotrzebowanie` Space Request (a stored request is matched to Owners' Properties as Inquiries), `/dla-wlascicieli` for Owners, `/logowanie` sign-in, `/haslo/nowe` and `/haslo/:token` password links; controller routes `POST /logowanie`, `DELETE /wyloguj`); `/panel` (browser + `:require_authenticated_user`, `live_session :owner_panel` with `on_mount {UserAuth, :require_authenticated}`: `/panel` overview with the offers table, its status filter kept as `/panel?status=…`, `/panel/zapytania` Inquiries (`Panel.InquiriesLive`: list with filters `status`, `nieruchomosc`, `zrodlo` and the selected Inquiry `z` kept in the address, detail with messages, reply, visit proposal and status change through `AwareRental.Inquiries`), `/panel/popyt` Demand (`Panel.DemandLive`: shares of the Space Requests created in the chosen period by Voivodeship, area band, move-in date and requirement through `SpaceRequests.demand_summary/2`, filters `woj` and `okres` kept in the address, and the Owner's open matched Space Request Inquiries through `Inquiries.list_owner_matched_requests/2` (following the chosen Voivodeship, whole-country requests included; 50 at a time with "Pokaż kolejne"), parameters only, each linking to `/panel/zapytania?z=<id>`; the overview shows the same data in its side blocks), `/panel/stawki` missing rents (`Panel.RentsLive`), `/panel/nieruchomosci/nowa` and `/panel/nieruchomosci/:id/edytuj` the five-step Add a Property form (`Panel.PropertyFormLive`, `:new`/`:edit`; the step is a socket assign, a new draft is patched to its edit URL once saved), `/panel/zrodla-danych` data sources (`Panel.DataSourcesLive`: CSV/xlsx Unit import with preview, column mapping and history through `AwareRental.Imports`); controller routes `GET /panel/oferty.csv?status=…` → `AwareRentalWeb.Panel.OffersExportController.show/2`, the Owner's offers as CSV through `AwareRental.CSV`, `GET /panel/zapytania.csv?status=…&nieruchomosc=…&zrodlo=…` → `AwareRentalWeb.Panel.InquiriesExportController.show/2`, the Owner's filtered Inquiries as CSV, and `GET /panel/zrodla-danych/szablon.csv` → `AwareRentalWeb.Panel.ImportTemplateController.show/2`, the import template); `/uploads/*` (stored photos, served by the endpoint plug `AwareRentalWeb.Plugs.Uploads` from `:uploads_dir` read at request time, with `x-content-type-options: nosniff` and `cache-control: public, max-age=31536000, immutable`; other paths pass through untouched; not part of `static_paths`); `/api/v1` (`:api` + `:api_key` pipelines, `AwareRentalWeb.Api.V1`: `POST /api/v1/units` → `UnitController.create/2`, Unit updates from an Owner's system through `AwareRental.Imports.apply_units/2`); `/dev` (LiveDashboard and Swoosh mailbox, dev only) |
| Pipelines (reviewer checks placement) | `:browser` (HTML, session, live flash, root layout, CSRF, secure headers, `:fetch_current_scope_for_user` assigning `@current_scope`), `:require_authenticated_user` plug (from `AwareRentalWeb.UserAuth`, piped for `/panel`), `:api` (accepts JSON; `AwareRentalWeb.Plugs.RequireJsonBody` answers 415 to a POST/PUT/PATCH body that is not `application/json`), `:api_key` (`AwareRentalWeb.ApiAuth`: `Authorization: Bearer <key>` through `AwareRental.ApiKeys.authenticate/1`, assigns an Owner-only `@current_scope` from `Scope.for_owner/1` with `user: nil`; every failure is the same 401). `:noindex` (`AwareRentalWeb.Plugs.NoIndex`, `x-robots-tag: noindex`; piped for `/panel`, and part of `:api`), `:canonical_property_path` (the Property page only). Page metadata: each public LiveView assigns a `%AwareRentalWeb.SEO{}` with `SEO.put/2` (it also sets `:page_title`; the Property page's comes from `AwareRentalWeb.SEO.PropertyPage.seo/1`, with JSON-LD), the root layout renders it through `Layouts.seo_tags/1`; the `:owner_panel` live_session and the sign-in/password LiveViews use `on_mount {AwareRentalWeb.SEO, :noindex}`. `AwareRentalWeb.ErrorHTML` renders Polish 404/500 pages from `controllers/error_html/`. Head tags are asserted on the dead render (`get/2` + `html_response/2`) through `AwareRentalWeb.HeadTags.read/1` and `json_ld/1` in `test/support/head_tags.ex`. The endpoint caps JSON bodies at 2 MB and renders `/api/**` errors (400, 404, 413, 500) as JSON through `AwareRentalWeb.ErrorJSON` |
| API docs for clients | `docs/api/<endpoint>.md` (e.g. `docs/api/units.md`) |

## Access rules (reviewer fails on any leak)

- `/panel/**` requires a signed-in, approved Owner user (the `:owner_panel` live_session).
- Sign-in gives one answer for a wrong password, an unknown email and an unapproved account.
- Password links are single-use and expire.
- `/api/v1/**` requires a valid, unrevoked API key and acts only for that key's Owner.
- Inquiries (`/panel/zapytania`, `/panel/zapytania.csv`) show, change and export only Inquiries on the signed-in Owner's Properties; every Inquiry id from the address or an event is resolved through `Inquiries.get_owner_inquiry!/2` (another Owner's, unknown or malformed id → not found). A hidden company shows as "Firma ukryta" with no Tenant name or email.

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
