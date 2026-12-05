# Decision log

Dated decision log: what, why, what was rejected.

- 2026-12-05: Claude kit set up.
- 2026-12-05: Properties are located by voivodeship (16), not by the specification's 11 regional markets; simpler and unambiguous. Rejected: the 11 markets. See ADR-0001.
- 2026-12-05: The map is MapLibre GL with OpenFreeMap tiles: both free, no API key, and the style URL is config so the tile source can change. Rejected: MapTiler and Mapbox (paid once live or busy), Leaflet (blurry raster zoom), Google Maps (per-load cost, data terms).
- 2026-12-05: The 16 voivodeships are a module in code (`AwareRental.Voivodeships`) and an enum column on a Property, not a table: a fixed list needs no join, no data in a migration and no reference rows for tests to protect. Rejected: a `voivodeships` table, built first on the guess that per-voivodeship market figures would live on it.
- 2026-12-05: The search has no distance filter yet. In the specification it widened the search around a regional market; with voivodeships it needs a place search (town or address plus radius), so an address-lookup service must be chosen first.
- 2026-12-05: Owner sign-in is work email and password; accounts are approved by hand before they can sign in. See ADR-0002. Rejected: open sign-up, magic-link sign-in.
- 2026-12-05: Registering with an email that already has an account shows the same confirmation and stores nothing, so the form can't be used to find out who has an account. Rejected: an error on the email field.
- 2026-12-05: daisyUI is removed; every component is hand-written Tailwind on the design tokens, as the project rules ask.
- 2026-12-05: Once a Property has Units, its available area and smallest Unit are recalculated from the available Units on every Unit change; with no Units left they read 0 and none. The search keeps reading plain columns. Rejected: computing them in every search query.
- 2026-12-05: "Zakwalifikowane" in the panel summary counts Inquiries that reached qualification (status qualified or visit), so it is never below "Wizyty na miejscu".
- 2026-12-05: A confirmation of availability older than 14 days shows "Potwierdź teraz" (`:availability_stale_after_days`); stale Properties stay in the search. A placeholder until open decision 7 is settled.
- 2026-12-05: The "Rynek" page (market figures, cost calculator, guides: T19–T21) is removed. Without a market data source or written guides it showed only AwareRental's own counts. Rejected: keeping the calculator on the Property page for now.
- 2026-12-05: File imports and the units API share one planner; files are read in a separate process capped at about 256 MB and 15 s, because spreadsheet files can be crafted to exhaust memory.
- 2026-12-05: The units API is push-only: an Owner's system sends changes with a key. The design's sync frequency and "Synchronizuj teraz" are not built. Rejected: pulling from an Owner's system, which has no defined source.
- 2026-12-05: At most four files are read at once (`AwareRental.Imports.ReaderSupervisor`, `max_children: 4`); a fifth upload is told to try again. The reader's heap and time limits are application config (`config :aware_rental, AwareRental.Imports`).
- 2026-12-05: A Space Request is matched once, when it is stored: one Inquiry of kind `space_request` per Owner, on that Owner's smallest published Property with enough available (else total) area in the same Voivodeship, or any Voivodeship for a nationwide request. Properties published later are not matched retroactively. A matching failure is logged and never undoes the stored request.
- 2026-12-05: When a Tenant hides the company, the Owner sees "Firma ukryta" and neither the Tenant's name nor email (list, detail, export, email); replies still go to the Tenant by email.
- 2026-12-05: The search has no card on the map: each row carries a link to its Property page. The card repeated the selected row and covered the map. Rejected: keeping the card for the Owner name, summary and photo.
- 2026-12-05: A Property's address carries a slug computed from its name (`/nieruchomosci/123-nazwa`); the id decides, and other slugs redirect permanently. Rejected: a stored slug column (names can change) and slugs without the id (names are not unique).
- 2026-12-05: Each Voivodeship has one indexable landing page (`/magazyny/<name>`); filtered, sorted and selected Search addresses are marked noindex. Rejected: indexing filter combinations.
- 2026-12-05: The map library loads as a separate script only on pages with a map (esbuild code splitting), which cut the main script from about 1.2 MB to 160 KB.
- 2026-12-05: Demand shares are shown only when a period has at least 5 Space Requests, so they cannot describe a single Tenant's request.
- 2026-12-05: `Plugs.Uploads` is plugged before `Plug.Static` in the endpoint. By default uploads live under `priv/static/uploads`, and in development `Plug.Static` raises (HTTP 400) for a file that exists there but is not in its `:only` list, so photos did not load. Found in a browser test.
- 2026-12-05: Every email has an HTML version in the site's look, built by one layout (`AwareRental.EmailLayout`) with HEEx so all values are escaped; the plain-text body stays. The logo is drawn from table cells, because mail apps block images and strip SVG.
- 2026-12-05: On the Search, the filter section is pinned and collapses to a slim bar once the list is scrolled (owner's request); a filter or sort change returns the list to the top. Map place names prefer Polish.
- 2026-12-05: A lost connection shows no notice (owner's request); the page reconnects silently.
