# User stories

The first version of AwareRental as user stories, from the [specification](https://claude.ai/artifact/HBPpxvDV94uBd2osNUYUoG) and the [designs](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8), both as of 2026-12-05. Where the two differ, the design is followed, because it is newer; each difference is listed under [Where the design goes beyond the specification](#where-the-design-goes-beyond-the-specification).

Terms are those of `CONTEXT.md`.

Since ADR-0001, a Property is located by **Voivodeship**, not by one of the specification's 11 Markets: wherever a story below says Market as a place a Property is in, read Voivodeship.

Interface labels are quoted in Polish, as they appear on screen. A story marked **Blocked** can't be finished until the numbered [open decision](#open-decisions) is settled.

| Screen | Stories | Design |
|---|---|---|
| Search | T1–T9 | [Wyszukiwarka](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-SearchB) |
| Property page | T10–T15 | [Nieruchomość](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-PropertyB) |
| Space Request | T16–T18 | [Zgłoś zapotrzebowanie](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-Zapotrzebowanie) |
| Market and guides | T19–T21 (dropped) | [Rynek i poradniki](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-Rynek) |
| For owners | O1–O3 | [Dla właścicieli](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-DlaWlascicieli) |
| Owner sign-in | O4–O6 | [Logowanie właściciela](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-Logowanie) |
| Owner panel | O7–O13 | [Panel właściciela](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-OwnerB) |
| Add a Property | O14–O17 | [Dodaj nieruchomość](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-DodajNieruchomosc) |
| Data sources | O18–O20 | [Źródła danych](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-ZrodlaDanych) |
| Inquiries | O21–O25 | [Zapytania](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-Zapytania) |
| Demand | O26–O27 | [Popyt](https://claude.ai/artifact/ToSVZbfhDW42FLsPwE2Fy8#artboard-Popyt) |

## Tenant

A Tenant uses every screen below without an account and without paying.

### Search

**T1. See Properties on a map and in a list.**
As a Tenant, I want to see the Properties as a list beside a map, so that I can judge location and details together.
- Each Property is one point on the map and one row in the list.
- Selecting a row or a point selects the same Property in both and turns its point into a label with its name; clicking a point also scrolls the list to its row. (The card on the map was dropped on 2026-12-05: the row carries the same facts.)
- Hovering a point enlarges it and shows the Property's name.
- The legend explains the three point statuses: available now, under construction, planned.
- The map zooms with "+" and "−".

**T2. Filter by Market.**
As a Tenant, I want to pick one of the 11 Markets or "Cała Polska", so that I only see Properties where I operate.

**T3. Filter by area.**
As a Tenant, I want to set the area I need, so that I skip Properties that are too small.
- "od X" keeps Properties whose available area is at least X; when available area isn't given, total area is compared.
- "Moduły do 2 000 m²" keeps Properties whose smallest Unit is at most 2 000 m².

**T4. Filter by when I need the space.**
As a Tenant, I want to say when I need the space, so that I see Properties ready by then.
- "Kiedykolwiek" shows everything, including under construction and planned.
- "Od zaraz" keeps only Properties available now.
- "W ciągu 6 / 12 miesięcy" adds Properties under construction whose completion date falls in that period.
- **Blocked** by decision 3.

**T5. Filter by technical requirements.**
As a Tenant, I want to filter by distance, Property type, clear height, cold storage, heating and "only with rent given", so that the results fit how I operate.
- Distance widens the search to 15, 25 or 50 km around the chosen location.
- Type is one of Big box, Małe moduły (SBU), Logistyka miejska, Lekka produkcja.
- Clear height keeps Properties of at least 8, 10 or 12 m.
- The advanced filters sit behind "Filtry zaawansowane", collapsed by default.
- **Blocked** by decisions 2 and 4.

**T6. Filters combine and apply at once.**
As a Tenant, I want every filter I set to apply together and immediately, so that I can narrow the results step by step.
- A Property must meet every set filter.
- Each change refreshes the list, the "Wyniki" count and the map points.
- "Wyczyść" resets simple and advanced filters alike.
- If the selected Property drops out of the results, the first result becomes selected.

**T7. Sort the results.**
As a Tenant, I want to sort by rent, area or availability date, so that the most suitable Properties come first.
- Rent, lowest first: Properties without a rent go last.
- Area, largest first, by available area.
- Date, earliest first: available now, then by completion date.
- **Blocked** by decisions 2, 3 and 6 (what the default "Dopasowanie" order means).

**T8. Nothing matches.**
As a Tenant whose filters match nothing, I want to be told and offered a Space Request, so that my search doesn't end there.
- The list says "Żadna nieruchomość nie spełnia tych filtrów" and the map shows no points.
- The Space Request banner stays under the list.

**T9. Open a Property.**
As a Tenant, I want to open a Property's page from its row in the list, so that I can read its details.
- The ">" link on a Property's row opens that Property's page.

### Property page

**T10. Read what I need to decide.**
As a Tenant, I want the Property's facts on one page, so that I can decide whether to write to the Owner.
- Status and the date availability was last confirmed.
- The six key facts, description, location map with distances, area, technical data, lease terms and the Market's data.

**T11. Look at photos.**
As a Tenant, I want to open a photo full size and move between photos, so that I can see the building.
- **Blocked** by decision 10 (real photos).

**T12. Send an Inquiry to the Owner.**
As a Tenant, I want to write to the Owner from the Property page, so that I talk to them directly.
- Required: name, company, work email (format checked), area needed, move-in date.
- Area needed is pre-filled with the Property's available area; move-in date with the search filter's value, else "Od zaraz".
- Sending shows a confirmation and creates an Inquiry the Owner sees in their panel.

**T13. Ask for a site visit.**
As a Tenant, I want to ask for a visit instead of only writing, so that I can see the Property.
- "Umów wizytę na miejscu" sends the same Inquiry marked as a visit request.
- The Owner sees it with the source "Prośba o wizytę".

**T14. Bring my adviser into the conversation.**
As a Tenant working with a Tenant Advisor, I want to add their email to my Inquiry, so that they follow the conversation.
- The field is optional.
- When given, the Tenant Advisor gets a copy of every message in the conversation.

**T15. Go back to my search.**
As a Tenant, I want "Wróć do mapy" to return me to the search as I left it, so that I don't set my filters again.
- Filters and the selected Property are kept.

### Space Request

**T16. Describe the space I need.**
As a Tenant who didn't find a fit, I want to describe what I need, so that Owners with matching space contact me, including for space that isn't on the map yet.
- Where and how much: Market or town, distance, warehouse area from–to, office area.
- When and how long: move-in date, lease length.
- Requirements: Property type, clear height, cold storage, heating, food-grade standard, high power connection, loading docks, free text.
- Contact: name, company, work email, phone, optional Tenant Advisor email.
- Sending shows a confirmation, emails the Tenant a copy and offers "Zgłoś kolejne".
- The request reaches Owners with matching space and counts in demand statistics.

**T17. Start from my search filters.**
As a Tenant coming from the search, I want the form pre-filled with my filters, so that I don't repeat them.
- Market, area and move-in date carry over from the banner and the menu link.

**T18. Choose whether Owners see my company name.**
As a Tenant, I want to choose between showing my company name and showing only the parameters, so that I control who learns we are looking.
- **Blocked** by decision 8.

### Market and guides

**Dropped on 2026-12-05.** T19 (market data), T20 (cost calculator) and T21 (guides and reports) were built as a "Rynek" page and then removed: with no market data source (open decision 5) and no written guides, the page showed only AwareRental's own offer counts and a calculator with empty fields. They can return when there is real market data or content.

## Owner

### For owners

**O1. Understand the offer.**
As an Owner who doesn't have an account, I want to see what I get, how it works and what it costs, so that I can decide to list my Properties.
- What I get, the three steps, the price and a link to an example panel.
- **Blocked** by decision 1 (the fee model).

**O2. Ask for an account.**
As an Owner, I want to register with my company, name, work email and phone, so that I can list Properties.
- Registering doesn't open the panel: the account is verified by hand first.
- After verification I get an emailed link to set my password.
- **Blocked** by decision 9 (how ownership is verified).

**O3. Ask for a call.**
As an Owner, I want to ask the AwareRental team to call me, so that I can ask questions before registering.
- "Umów rozmowę" sends my details to the team and confirms it.

### Owner sign-in

**O4. Sign in.**
As an Owner, I want to sign in with my work email and password, so that only I manage my Properties.
- Correct details open the panel; wrong or missing ones show a message by the form.
- Every panel screen requires a signed-in Owner.

**O5. Reset my password.**
As an Owner who forgot their password, I want a link to set a new one, so that I can get back in.
- The confirmation is the same whether or not an account has that email.
- The link expires.

**O6. Sign out.**
As an Owner, I want to sign out, so that nobody else uses my panel.

### Owner panel

**O7. See the occupancy of my Properties.**
As an Owner, I want each Property as a bar of its Units, so that I see at a glance what is let and what is free.
- A Unit is let, in negotiation, available or in preparation, with the end of its lease.
- The summary shows six numbers: Properties, available m², views, Inquiries, qualified, site visits.
- "Pokaż wszystkie" expands the full list of Properties.
- An Owner sees only their own Properties.

**O8. Confirm availability.**
As an Owner, I want to confirm a Property's availability in one click, so that Tenants see the offer is current.
- Confirming stores today's date, which Tenants see on the Property page.
- When the last confirmation is older than the threshold, the button becomes a warning, "Potwierdź teraz".
- **Blocked** by decision 7 (the threshold, and whether stale offers leave the results).

**O9. Set a completion date.**
As an Owner, I want to set when a Property under construction will be ready, so that Tenants planning ahead find it.
- The date drives the "W ciągu 6 / 12 miesięcy" filter (T4).

**O10. Edit a Unit.**
As an Owner, I want to open a Unit from the occupancy bar and change its area, status, tenant and lease end, so that my availability stays right.

**O11. Fill in missing rents.**
As an Owner, I want a list of my offers without a rent and to fill them in, so that they show up in rent-filtered and rent-sorted results.

**O12. Review all my offers in a table.**
As an Owner, I want a table of all my offers that I can filter by status and export, so that I can work with them elsewhere.

**O13. See the site as a Tenant.**
As an Owner, I want to switch to the Tenant's view, so that I see how my Properties look.
- A Property's name in the panel opens that Property's page.

### Add a Property

**O14. Add a Property by hand.**
As an Owner, I want to add a Property step by step, so that Tenants see what they need.
- Step 1, basics: name, address, Market, type, status; a completion date when the status is under construction or planned.
- Step 2, area: total area, smallest Unit, office area, and the Units (area, status, optional tenant, lease end), added and removed one by one.
- Step 3, technical data: clear height, column grid, floor load, fire protection, loading, lighting, certificate; cold storage, heating, food-grade standard.
- Step 4, lease terms: base rent, service charge, shortest lease.
- Step 5: photos (the first is the main one) and description.
- Steps can be opened in any order.

**O15. Save a draft.**
As an Owner, I want to save an unfinished Property, so that I can complete it later.
- A draft is not visible to Tenants.

**O16. Publish.**
As an Owner, I want to publish once the basics and the area are filled in, so that I get Inquiries before every detail is entered.
- Publishing needs steps 1 and 2 only.
- A published Property appears in the search and in my occupancy view.
- Publishing confirms availability with today's date.

**O17. Cancel.**
As an Owner, I want to leave the form without saving, so that a mistaken start leaves nothing behind.

### Data sources

**O18. Import offers from a file.**
As an Owner with many Properties, I want to upload a CSV or Excel file, so that I don't retype my offers.
- One row is one Unit; files up to 10 MB; a template can be downloaded.
- Before anything is saved, a preview shows the column mapping and how many Units will be added, changed or rejected.
- A row with an error is named, with the reason, and skipped.
- Nothing is saved until I confirm; cancelling saves nothing.

**O19. Connect my system.**
As an Owner, I want my own system or CRM to send availability changes, so that my offers update themselves.
- An access key, shown once, and the time it was last used.
- "Połącz", "Wygeneruj nowy klucz" and "Rozłącz".
- The API reference on the page; the full document is `docs/api/units.md`.
- Built as a push API: the Owner's system sends changes. The design's sync frequency and "Synchronizuj teraz" are not built, because nothing defines where AwareRental would pull from.

**O20. See the import history.**
As an Owner, I want each import's date, source and counts of added, changed and failed rows, so that I can check what changed and when.

### Inquiries

**O21. See everything in one list.**
As an Owner, I want Inquiries, visit requests and matching Space Requests in one list, so that none is missed.
- Each row shows what is needed, the Property, the source, the date and the status.
- The list filters by status, Property and source, and shows the result count.
- An Owner sees only what was sent about their Properties or matches their free Units.

**O22. Read one in detail.**
As an Owner, I want the details and the messages of an Inquiry, so that I can answer well.
- Property, area needed, move-in date, source, whether a Tenant Advisor is in the conversation, and the message history.

**O23. Reply.**
As an Owner, I want to reply from the panel, so that the conversation stays in one place.
- The reply goes to the Tenant, and to the Tenant Advisor if there is one.
- Replying to a new Inquiry marks it as taken up ("Podjęte").

**O24. Propose a site visit.**
As an Owner, I want to propose a visit in one click, so that a promising Inquiry moves forward.
- It sends the proposal and sets the status to "Wizyta".

**O25. Track the status.**
As an Owner, I want to move an Inquiry through new, taken up, qualified, visit and closed, so that I know where each stands.
- Changing the status updates "Zakwalifikowane" and "Wizyty na miejscu" in the panel summary.
- The list can be exported to a file.

### Demand

**O26. See what Tenants are looking for.**
As an Owner, I want the share of active Space Requests by Market, area band, move-in date and requirement, so that I can shape my offer and my building plans.
- Filtered by Market and by period (30 days, 90 days, 12 months).
- One Space Request can count in several categories.

**O27. Answer a matching Space Request.**
As an Owner, I want the Space Requests that fit my free Units, with a way to answer, so that I can reach a Tenant who hasn't found me.
- "Odpowiedz" starts a conversation that then appears in my Inquiries.
- Whether I see the Tenant's company name follows their choice (T18).

## Search engines

Added on 2026-12-05, after the specification: nothing in it or in the designs covers this.

**S1. Be found by search engines.**
As the business, I want every public page to describe itself to search engines, so that Tenants searching for warehouse space find AwareRental.
- Each page has its own title, description and canonical address, and a preview for social sharing.
- Panel, sign-in and filtered search pages are kept out of search results.

**S2. Readable Property addresses.**
As a Tenant, I want a Property's address to name it, so that I can tell what a link is before opening it.
- `/nieruchomosci/123-panattoni-park-pruszkow-vi`; the bare id redirects there.

**S3. Rich results for a Property.**
As the business, I want each Property page to carry structured data, so that search engines can show its name, place and size.

**S4. A page per Voivodeship.**
As a Tenant searching for "magazyny do wynajęcia" in my region, I want a page for that Voivodeship, so that I land on its Properties directly.

**S5. A sitemap and crawler rules.**
As the business, I want a sitemap of all published Properties and rules for crawlers, so that new Properties are indexed quickly and private pages are not.

**S6. Fast pages.**
As a Tenant, I want pages to load quickly, so that I don't give up; search engines rank on this too.
- The map script loads only on pages that show a map.

## Where the design goes beyond the specification

The specification proposed eight of the screens before they were drawn. The drawn screens add or change these points:

| Screen | In the design, not in the specification |
|---|---|
| For owners | Accounts are verified by hand; the password is set through an emailed link. |
| Space Request | Phone, lease length, a free-text requirement and "Później" as a move-in date; the Tenant gets a copy by email. |
| Market and guides | "Existing space" among the Market's data; five guides and three reports are named. |
| Owner sign-in | The reset confirmation doesn't reveal whether an account exists. |
| Inquiries | "Zaproponuj wizytę", which sets the status to "Wizyta". |
| Add a Property | Publishing confirms availability with today's date; food-grade standard is a technical field. |
| Data sources | One row is one Unit; the 10 MB limit; rows with errors are skipped; a link to API documentation. |
| Owner panel | "Wyloguj" and "Dodaj nieruchomość" in the menu. |

One inconsistency inside the design: the Add a Property form takes the service charge in zł/m², the cost calculator takes it in €/m². The calculator adds it to a rent in €, so one of the two is wrong.

## Open decisions

The specification's list, numbered as there. Each blocks the stories named.

| # | Decision | Blocks |
|---|---|---|
| 1 | The Owner's fee model, and confirmation that the Tenant pays nothing | O1 |
| 2 | Rents, service charges and shortest lease for each Property | T5, T7, O11 |
| 3 | Completion dates of Properties under construction and planned | T4, T7 |
| 4 | Technical fields of each Property: type, clear height, cold storage, heating, smallest Unit | T5 |
| 5 | Market data, its source and how often it is updated | T19 |
| 6 | What sorting by "Dopasowanie" means | T7 |
| 7 | After how many days without confirmation the warning shows, and whether a stale offer leaves the results | O8 |
| 8 | Whether an Owner sees the Tenant's company name in a Space Request | T18, O27 |
| 9 | How an Owner account is verified as belonging to the real owner | O2 |
| 10 | Real photos of the Properties | T11 |

## Out of scope for the first version

Proposed in the specification, to be confirmed: signing leases and payments on the platform; automatic reservation of space; a Tenant account or panel; sale of buildings and land; markets outside Poland and other languages.
