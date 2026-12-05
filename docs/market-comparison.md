# AwareRental compared with existing solutions in Poland and Europe

Research date: 2026-12-05. Numbers in square brackets refer to the sources in section 9.

## 1. Short answer

- **Where AwareRental is different (high confidence for Poland).** None of the seven broker-run warehouse search sites checked shows a rent for a building, and all of them route the tenant to the broker's own staff, not to the building's owner. AwareRental shows rents where the owner gives them and sends the tenant's message to the owner.
- **The owner-confirmed availability date is rare (medium confidence).** Only one Polish site (Knight Frank's SpaceFinder) shows any data date on a listing, and it looks like an automatic refresh. This is medium confidence because only one listing per site was opened.
- **The tenant's "space request" and the owner panel have no public equivalent on those sites (medium confidence).** Nothing comparable was found on any broker site, but features behind logins were not checked.
- **The closest functional rival is not a search site (medium confidence).** REDD, a Polish paid data platform, tells owners it shows "which companies are seeking rental spaces" and lets them serve tenants "directly, without any commission fees". Its tools are behind a login and were not seen.
- **Where AwareRental is behind (high confidence).** It has example data only, while broker sites list 392 to 958 Polish warehouse buildings or parks each. It also lacks a distance search, an English version, market reports and a human adviser, all of which those sites offer.
- **Main risks.** (1) Supply: owners already get nationwide exposure through brokers without entering any data. (2) Rents: hiding rents is the market norm, so owners may leave them blank. (3) The fee model is undecided, and the only public prices found for comparable services are per-listing fees and data subscriptions.
- **Limit of this research.** Several large European marketplaces (LoopNet, Idealista, Funda in Business, SeLoger) block automated reading, so the European picture is thinner than the Polish one.

## 2. Scope and method

**What was compared.** AwareRental's first version, as described in the repository documents, against products a Polish tenant or landlord could use today to find or market warehouse and industrial space, and against the closest European equivalents.

**How.** Each product's own public pages were opened on 2026-12-05 and read as text. Web search was used only to find addresses. Listing counts are the figures the sites showed on that day.

**Limits.**

- Public pages only. Anything behind a login (broker client portals, portal advertiser accounts, REDD's platform) was not seen.
- Usually one results page and one listing per site were read. A filter that loads only in the browser may have been missed, so "not found" means "not found on the pages read", not "does not exist".
- Some pages were read through an automatic page summariser rather than as raw text (JLL home page, Cushman & Wakefield, AXI IMMO, Tabelaofert, Stockspots).
- AwareRental is a first version with example data. No real landlord is live on it. Its features are compared as built, not as proven in use.
- Who pays the broker's commission in a Polish warehouse lease could not be established from a source. Only JLL's statement that its advice to tenants is free was found [1].

**Not verified** (left out of the comparison):

| Product | Why |
|---|---|
| CBRE Poland property search | Site refused automated access (HTTP 403) |
| "IndustrialGo" (Newmark) | No evidence the name exists; Newmark's portal is polskamagazyny.pl |
| BNP Paribas Real Estate Poland listings | Only market reports found in search; no listing search located |
| Prologis Poland availability search | Site did not respond |
| SEGRO Poland availability search | Country page opened; no property search located |
| LoopNet UK, France, Spain (own sites) | HTTP 403; described in 5.1 from other sources only |
| Belbex, Business Immo | HTTP 403 |
| Idealista, SeLoger Bureaux & Commerces | HTTP 403 |
| Funda in Business | Bot check; only the menu was readable [66] |
| ImmoScout24 search results | Bot check; only the category and advertiser pages were readable |
| Stowga | Site did not respond |
| VTS | HTTP 403 |
| Gratka warehouse category | Site opened, category address not located; same operator as Morizon [29] |
| NBP property market reports | Bot check |
| Flexe | US product; not checked |
| Commercial-only listing portals in Poland | One search found none; not researched further |

## 3. AwareRental today

AwareRental is a Polish-language website for renting warehouse and production space in Poland. A tenant (a company looking for space) searches on a map without an account and without paying, and writes to the building's owner (the developer or landlord), not to a broker. Owners list their own buildings and manage them in a signed-in panel. It is a first version running on example data (64 example buildings); no real owner is live yet.

**What it has** (from `README.md`, `docs/user-stories.md`, `.claude/work/review.md`):

- Map and list search with filters: voivodeship (one of Poland's 16 regions), minimum area, small units, move-in timing (now, within 6 or 12 months), building type, clear height (usable height under the roof structure), cold storage, heating, "only with rent given".
- Three building statuses: available now, under construction, planned.
- Sorting by rent, area or availability date.
- A building page with the date the owner last confirmed availability, technical data and lease terms (base rent, service charge, shortest lease).
- An inquiry form that goes to the owner, a site-visit request, and an optional adviser's email that is copied on every message.
- A space request: the tenant describes what they need, matching owners are notified, and the tenant can hide the company name.
- Owner panel: occupancy unit by unit, one-click availability confirmation, inquiries with replies and statuses, demand statistics from space requests, a list of buildings missing a rent, CSV export.
- Unit import from CSV or Excel with a preview, and an API through which an owner's own system pushes unit changes (`docs/api/units.md`).
- A landing page per voivodeship, a sitemap and structured data for search engines.

**In progress** (`.claude/work/scale/plan.md`): a paged list, clustered map points, a list that follows the visible map area, background email sending. Clicking a map point scrolls the list to that building's place.

**What it does not have yet:**

- Real owners, real buildings or real photos.
- A fee model: the owner pays, but the price is a placeholder.
- A search by distance from a town or address (it needs an address-lookup service).
- Working email in production: no mail service is configured and sender addresses are placeholders.
- Limits against abuse on public forms, sign-in and the API.
- An admin screen: owner accounts are approved by hand with a developer command, and how ownership is verified is undecided.
- Market data, guides or a cost calculator: the "Rynek" page was built and removed because there was no data source.
- A tenant account, saved searches or alerts.
- Languages other than Polish; sale offers; markets outside Poland.
- Pulling data from an owner's system (the API is push-only).
- Re-matching of space requests against buildings published later.
- A decided staleness rule: the 14-day warning is a placeholder and stale buildings stay in results.

## 4. The landscape in Poland

### 4.1 Broker-run warehouse search sites

A broker (also "agent" or "adviser") is a firm that helps a tenant find space or helps a landlord fill it. Every large advisory firm checked runs its own warehouse finder. They share a pattern: wide coverage of the same developer parks, no rents, and a contact form or phone number that leads to the broker.

- **[magazyny.pl](https://www.magazyny.pl/) (JLL).** Run by Jones Lang LaSalle Sp. z o.o. [1][3]. The older address warehousefinder.pl now redirects to it [2]. It has map and list views and an area filter; other filters were not visible on the pages read [3]. Listings show region and available area but no rent, and the inquiry form goes to JLL [4]. JLL states its advice to tenants is free and that it supports leases "od 2 tys. m² wzwyż" (from 2,000 m²) [1][4]. Polish and English; visitor accounts and a favourites list exist [3].
- **[industrial.pl](https://industrial.pl/) (Cushman & Wakefield).** Filters: region, voivodeship, city, area, "available now", eco certificate [6]. No map in the search (a separate map page is linked) [5]. Availability reads "ZAPYTAJ" (ask); a listing shows clear height, column grid and floor load, a regional rent range but no rent for the building, and two named brokers [7]. Also offers market reports, a public-aid calculator and a build-to-suit request link [5]. Polish and English.
- **[warehouses.pl](https://warehouses.pl/) (Colliers).** The terms name Colliers Poland Sp. z o.o. as administrator [10]. 392 results; filters include status (existing, under construction, planned), net height, floor load, fire load and building depth [9]. Available area is shown only after login ("zaloguj się") and rent reads "skontaktuj się" [9]. Use is free but part of the content needs registration [10]. Each listing names Colliers brokers with phone and email [9].
- **[warehousemarket.pl](https://warehousemarket.pl/) (Savills).** Linked from Savills Poland's site [11]. 781 buildings; filters are text, voivodeship and area; a map view exists [13]. Rent and available area read "Skontaktuj się z doradcą" (contact the adviser) [13][14]. The site says Savills advisers will negotiate lease terms on the tenant's behalf [12].
- **[spacefinder.pl](https://spacefinder.pl/magazyny-do-wynajecia/) (Knight Frank).** Linked from Knight Frank Poland's site; the contact page names Knight Frank Sp. z o.o. [15][17]. 887 results; filters: voivodeship, city, available area, park name, year built, status [16]. A listing shows a hall-by-hall availability table, clear height, and "Ostatnia aktualizacja danych" (last data update) with a date and time; rent reads "Skontaktuj się" [18]. The contacts are Knight Frank negotiators [18]. Polish and English.
- **[axiimmo.com](https://www.axiimmo.com/en/warehouse-space/) (AXI IMMO, a Polish advisory firm).** 958 listings to let in Poland [19]. The richest filter set seen: location with a +15 or +25 km radius, minimum unit, height, cold room, heating, light production, and type (big box, SBU, last-mile) [19]. "Big box" means a large distribution building; "SBU" (small business unit) means small units for local firms. Rent reads "Ask for price" and the availability date reads "Access data by logging in" [20]. Contacts are AXI IMMO agents [20]. Its listings also appear on Tabelaofert [30].
- **[polskamagazyny.pl](https://polskamagazyny.pl/) (Newmark Polska).** The footer still reads "© Cresa Polska"; the site says Newmark Polska continues Cresa Polska's business [21][23]. 652 buildings; filters: region, area, status, building height (two bands), fire protection [22]. No rents; named consultants and a call-back widget [21]. Polish, English and Chinese [21].

### 4.2 General property portals

These are advertising sites: the lister pays, prices are usually shown, and the tenant contacts whoever placed the advert. Their warehouse listings are mostly smaller, older or single buildings rather than developer parks (inference from the first results pages).

- **[Otodom](https://www.otodom.pl/pl/wyniki/wynajem/haleimagazyny/cala-polska).** 5,673 hall and warehouse rental adverts, with a map view and prices in total and per m² [24]. Adverts are labelled private or agency [24]. A listing shows area, height, advertiser type and "Ostatnia aktualizacja" (last update) with a date [25]. Listing is paid through tiered packages, with price lists for individuals, agents and developers [26].
- **[OLX](https://www.olx.pl/nieruchomosci/hale-magazyny/wynajem/).** Over 1,000 rental adverts in "Hale i Magazyny"; filters for price, area and private versus agency or developer; each card shows a price and a posting date [27].
- **[Domiporta](https://www.domiporta.pl/magazyn/wynajme).** 1,535 warehouse rental adverts; sells subscriptions to agencies and developers [28].
- **[Morizon](https://www.morizon.pl/do-wynajecia/komercyjne/).** 21,770 commercial rental adverts with a "hale, magazyny" subcategory; operated by Grupa Morizon-Gratka, which also runs Gratka [29]. The warehouse count was not found.
- **[Tabelaofert.pl](https://tabelaofert.pl/wynajem/magazyny).** 800 warehouse offers with prices; listers are mostly agencies, and some adverts are marked "Oferta bezpośrednia" (direct offer) [30].
- **Nieruchomosci-online.** Has a general search with a map [31]; warehouse details were not established.

### 4.3 Developers' own availability pages

Developers do publish what is available and do name their own leasing staff, so a tenant can already go direct. Each site covers only that developer's buildings, and none of those read shows a rent.

- **[Panattoni](https://panattonieurope.com/pl-pl/znajdz-nieruchomosc).** "Znajdź magazyn" lists parks with a status label ("Dostępny teraz", "Planowane"), region and size [32]. A park page gives the available area, clear height, column grid, docks, a building plan, and a named leasing manager with phone and email [33].
- **[7R](https://7rsa.pl/).** Each warehouse page has a status ("Dostępne", "Planowane"), total area, minimum unit and clear height, plus an "ask about space" button [34][35]. Polish, English, Czech and German.
- **[Hillwood Polska](https://www.hillwood.pl/nieruchomosci-lista/).** Map and list with a voivodeship filter and labels for planned and fully let parks [36]. A park page gives available area, minimum unit, clear height, a downloadable plan and two named leasing staff [37].
- **[CTP](https://ctp.eu/pl/industrial-warehouse-office-finder/poland/).** A property finder per country with a built or planned filter and an "available now" switch; it states 21 parks in Poland [38].
- **[Accolade](https://accolade.eu/pl/lease/).** A leasing search across its countries with filters for available area and for existing versus under construction; 55 results; contact is its leasing email [39]. It states 35 parks in Poland [40].
- **[Logicor](https://www.logicor.eu/en/eu/properties).** An "Available Properties" search with map and list views and a country filter that includes Poland [41]. Details not established.
- **[MLP Group](https://mlpgroup.com/parki/).** Park pages with a leasing email, phone and inquiry button; available area was not shown on the page read [42].
- **[P3](https://www.p3parks.com/our-locations).** A "Property Finder" covering 11 countries including Poland, with email alerts "when space becomes available" [43]. Details not established.
- **Marq Logistics.** The former GLP Europe address (eu.glp.com) now serves Marq's site, which has a property search by country and a Polish version [44]. Polish details not established.

## 5. The landscape in Europe

### 5.1 Commercial-property marketplaces

- **[BureauxLocaux](https://www.bureauxlocaux.com/) (France), becoming LoopNet.** Part of CoStar Group since 2021; the site announces "BureauxLocaux devient LoopNet" [45][46]. It states 60,000 adverts and over 1,500 partner professionals [46]. It shows 17,655 rental adverts for warehouses and workshop premises, many with a rent per m² per year and a named agency [47]. Tenants can hand their search to a professional ("Confier ma recherche"), set alerts, and look up price estimates [45]. Whether an owner can list without an agent was not found.
- **LoopNet in the UK and Spain (CoStar).** Not opened directly. A trade article reports that CoStar rebranded its UK portal Realla as LoopNet in November 2022 and bought the Spanish portal Belbex in 2017 [48]. BureauxLocaux's footer links to LoopNet France, UK and Spain [45]. So the example names Realla and BureauxLocaux are being replaced by one brand; Belbex's current state was not verified.
- **[ImmoScout24 Gewerbe](https://www.immobilienscout24.de/gewerbe.html) (Germany).** A general portal with a "Hallen/Produktion" category, search by rent per month or per m², area bands and a radius up to 50 km [49]. Owners can place adverts themselves, for 14 days to 3 months, with basic, top and premium placements; the site's header advertises listing "ab 0 €" (from 0 €) [50].
- **[Logivest](https://www.logivest.de/) (Germany).** A logistics-property broker and consultancy with its own search: a map on which a search area can be drawn, and filters including hall height [51][52]. A listing read showed the rent as "Auf Anfrage" (on request) and "Provision für Mieter: Ja" (commission payable by the tenant) [52].
- **[Immoweb](https://www.immoweb.be/en/search/industrial-premises/for-rent) (Belgium).** 2,369 industrial premises for rent [53]. Other points not found.
- **[Sreality](https://www.sreality.cz/hledani/pronajem/komercni/sklady) (Czech Republic).** Run by Seznam.cz; 4,015 warehouse rental results with a price per month and per m², a map and saved searches; it has a separate entrance for estate agencies [54].

### 5.2 On-demand warehousing

These sell storage and handling as a service (pallet positions, order fulfilment, short terms) through a logistics operator, usually called a 3PL. The customer does not sign a lease with a building owner. They are a different product, and relevant only as the "book it online" alternative for small or short-term needs.

- **[Stockspots](https://www.stockspots.eu/) (Netherlands).** "Book flexible warehouse space and fulfillment"; logistics providers offer idle space and shippers search or send a request [55]. Pricing not found.
- **[Waredock](https://www.waredock.com/).** E-commerce fulfilment through a warehouse network in several countries including Poland; sold by proposal [56].
- **[Warehousing1](https://warehousing1.com/) (Germany).** Fulfilment and storage booked through one portal, with a stated network of over 1,000 locations [57].
- **[Spacefill](https://spacefill.com/fr/) (France).** Now presents itself as supply-chain software (order management, stock, shipping, 3PL management) [58]. A warehouse marketplace was not visible on its home page.

### 5.3 Landlord-side tools and data platforms

- **[REDD](https://www2.reddplatform.com/en/) (Poland).** A paid data platform for commercial property, not a public search. It describes itself as a "single source for lease rates, available spaces and transaction history" with "landlord contact information", and states 1,500 warehouse parks and 6,400 units for lease [59]. To owners it offers market answers such as "What are tenants actively seeking in the market?" and the chance to "serve interested tenants directly, without any commission fees" [59]. Prices: 990 PLN for one user and one region, 2,490 PLN for one user nationwide, 4,990 PLN for three users, each a minimum net price per month, plus an API [60]. English and Polish.
- No other landlord-side tool was verified. VTS could not be opened.

### 5.4 Market data sources in Poland

- **Broker reports.** Every broker site in 4.1 has a reports section. Knight Frank, Savills and AXI IMMO list quarterly warehouse market reports [62][63][65]; Newmark adds a warehouse map [64]; Cushman & Wakefield shows a regional rent range on listings [7].
- **REDD.** Publishes warehouse market reports and says it is the exclusive provider of commercial property data to Statistics Poland (GUS) and Eurostat [59][61].
- **Open data.** Not established. NBP's pages could not be opened.

## 6. Comparison table

Values: yes, no, partly, or not found (not seen on the public pages read). The table is split in two for width; rows are the same.

**Table A: the tenant's side**

| Product | Who lists | Tenant talks to | Coverage | Map search | Rent shown | Availability date | Clear-height filter | Status filter | Cold-storage filter | Tenant can post a requirement |
|---|---|---|---|---|---|---|---|---|---|---|
| AwareRental | Owners | Owner | Poland | yes | yes, if owner gives it | yes (owner confirms) | yes | yes | yes | yes |
| magazyny.pl (JLL) | Broker | Broker | Poland | yes | no | no | not found | not found | not found | not found |
| industrial.pl (C&W) | Broker | Broker | Poland | partly | no | no | no | partly | no | partly |
| warehouses.pl (Colliers) | Broker | Broker | Poland | not found | no | not found | yes | yes | not found | not found |
| warehousemarket.pl (Savills) | Broker | Broker | Poland | yes | no | no | no | no | no | not found |
| spacefinder.pl (Knight Frank) | Broker | Broker | Poland | yes | no | yes (data timestamp) | no | yes | no | not found |
| axiimmo.com (AXI IMMO) | Broker | Broker | Poland | yes | no | no | yes | no | yes | not found |
| polskamagazyny.pl (Newmark) | Broker | Broker | Poland | partly | no | not found | yes | yes | no | not found |
| Otodom | Agencies, private, developers | Advertiser | Poland | yes | yes | yes (last update) | not found | not found | not found | not found |
| Panattoni | Itself | Owner's leasing staff | Own parks | not found | no | no | not found | partly | not found | not found |
| REDD | Data provider | Owner (per REDD) | Poland and CEE | yes | behind paywall | not found | not found | not found | not found | partly |
| BureauxLocaux (France) | Professionals | Agency | France | not found | yes | not found | not found | not found | not found | yes |
| Logivest (Germany) | Broker | Broker | Germany | yes | no | not found | yes | not found | not found | not found |

**Table B: the owner's side and commercial terms**

| Product | Owner self-service | Unit occupancy view | Demand statistics | Bulk import or API | Languages | Price | Sources |
|---|---|---|---|---|---|---|---|
| AwareRental | yes | yes | yes | yes | PL | Undecided | Repository docs |
| magazyny.pl (JLL) | not found | not found | not found | not found | PL, EN | Free advice for tenants | [1][2][3][4] |
| industrial.pl (C&W) | no | not found | not found | not found | PL, EN | not found | [5][6][7] |
| warehouses.pl (Colliers) | not found | not found | not found | not found | PL, EN | Free; registration for some data | [8][9][10] |
| warehousemarket.pl (Savills) | not found | not found | not found | not found | PL | not found | [12][13][14] |
| spacefinder.pl (Knight Frank) | not found | not found | not found | not found | PL, EN | not found | [16][17][18] |
| axiimmo.com (AXI IMMO) | not found | not found | not found | not found | EN, PL | not found | [19][20] |
| polskamagazyny.pl (Newmark) | not found | not found | not found | not found | PL, EN, ZH | not found | [21][22][23] |
| Otodom | yes (advertiser account) | not found | not found | not found | PL | Paid listing packages | [24][25][26] |
| Panattoni | not applicable | not applicable | not applicable | not applicable | PL, EN | not applicable | [32][33] |
| REDD | yes (per REDD) | not found | yes (per REDD) | yes (API offered) | EN, PL | 990 to 4,990 PLN per month | [59][60] |
| BureauxLocaux (France) | For professionals | not found | not found | not found | FR | not found | [45][46][47] |
| Logivest (Germany) | not found | not found | not found | not found | DE | Tenant commission seen on a listing | [51][52] |

## 7. Differences in both directions

### What AwareRental does that the others, as far as verified, do not

1. **One search across owners that ends at the owner.** Broker sites end at the broker [4][7][9][14][18][20][21]. Developer sites end at the owner but cover one portfolio each [32][36].
2. **Rents for modern warehouse space, with a rent filter and sort.** No broker site and no developer site read shows a building's rent [4][7][9][13][18][20][33][37]. Portals show prices, but for a different kind of stock [24][27].
3. **A date the owner confirmed availability.** SpaceFinder shows a data timestamp (05:26 on the day of reading, which suggests an automatic refresh; inference) [18]. Otodom shows a last-update date [25]. No site shows a confirmation by the owner.
4. **A space request matched to owners, with the option to hide the company name.** The nearest things found: a build-to-suit request at Cushman & Wakefield [5], "Confier ma recherche" at BureauxLocaux, which goes to professionals [45], and REDD's claim to show owners who is searching [59].
5. **Everything visible without an account.** Colliers hides available area and AXI IMMO hides availability dates behind a login [9][20].
6. **A free owner panel with unit occupancy, demand statistics, file import and an API.** Not found on any public page. REDD offers data management, demand insight and an API as a paid subscription [59][60].
7. **Copying the tenant's own adviser on the conversation.** Not found elsewhere.

### What the others do that AwareRental does not

1. **Real inventory.** 958 (AXI IMMO), 887 (Knight Frank), 781 (Savills), 652 (Newmark) and 392 (Colliers) buildings, against 64 examples [19][16][13][22][9].
2. **Search by distance.** AXI IMMO offers +15 and +25 km; ImmoScout24 up to 50 km; Logivest lets the user draw an area [19][49][52].
3. **Other languages.** English on most broker sites; Chinese at Newmark; Czech and German at 7R [21][34].
4. **Market reports, maps and calculators.** On every broker site [5][62][63][64][65]. AwareRental removed its market page.
5. **A human who advises and negotiates, free to the tenant.** JLL and Savills say so directly [1][12].
6. **More than rental.** Sale, land and build-to-suit at JLL, Cushman & Wakefield and Colliers [3][5][8].
7. **Deeper technical detail.** Fire load, floor load and depth filters at Colliers; hall-by-hall tables at Knight Frank; building plans at Panattoni and Hillwood [9][18][33][37].
8. **Tenant accounts, favourites and alerts.** JLL, Otodom, OLX, P3, BureauxLocaux [3][25][27][43][47].
9. **A named person with a phone number on every listing** [7][9][14][18][33].

## 8. Implications for the owner

1. **Positioning (inference).** The open space is between broker finders (whole market, no rents, broker contact) and developer sites (direct, one portfolio). "Rents and confirmed availability from the owner, across owners" is a claim no site read can make today.
2. **Cold start (inference from evidence).** The same parks (7R, Panattoni, P3, Hillwood, CTP) appear on several broker sites at once [4][7][13][16][22]. Owners therefore already get national exposure without entering data. AwareRental has to offer what brokers do not give owners: direct inquiries and demand statistics. File import and the API lower the effort, but they are not the reason to join.
3. **Why brokers dominate (partly inference).** For the tenant the broker is free, covers every owner and negotiates [1][12]. A direct platform removes none of that unless it has most of the market's space. The optional adviser field is a sensible hedge. Who pays the broker in Poland was not established from a source.
4. **Rents are the hardest promise (inference).** All seven broker sites and every developer page read hide them. If owners leave rents blank, the "only with rent" filter and rent sorting return little. Expect resistance and decide early whether a rent or a range is required.
5. **Table stakes.** Map, area filter, status (existing, under construction, planned), technical data (height, column grid, floor load), a named contact, English and market reports appear on nearly every broker site. AwareRental has the first four and lacks the last three.
6. **Freshness has to be kept (inference).** A confirmation date that is weeks old is worse than no date. The 14-day placeholder and the rule for stale buildings are product decisions, not details.
7. **Pricing models seen.** Broker finders: free to tenants, no public price for owners. Portals: paid per advert in tiers (Otodom, ImmoScout24) or by subscription (Domiporta) [26][50][28]. Data platform: 990 to 4,990 PLN per month per user tier (REDD) [60]. No per-inquiry or success-fee price for owners was found anywhere.
8. **Watch REDD and LoopNet (inference).** REDD already holds Polish warehouse data and sells owners "direct, no commission" contact with tenants [59]; a public search on top of that data would overlap heavily with AwareRental. CoStar is folding its European portals into LoopNet [45][48]; no Polish LoopNet site was found, and none was searched for specifically.

## 9. Sources

All accessed on 2026-12-05.

1. https://magazyny.pl/ (magazyny.pl, home page)
2. https://warehousefinder.pl/ (redirects with HTTP 301 to https://www.magazyny.pl/en)
3. https://www.magazyny.pl/magazyny-do-wynajecia ("Magazyny na wynajem w całej Polsce => Magazyny.pl")
4. https://www.magazyny.pl/magazyny-do-wynajecia/7-r-park-orzesze ("7R Park Orzesze - magazyny do wynajęcia => magazyny.pl")
5. https://industrial.pl/ (Industrial.pl, home page)
6. https://industrial.pl/magazyny-do-wynajecia (Industrial.pl, warehouses for rent)
7. https://industrial.pl/magazyny-do-wynajecia/trojmiasto/2-7r-city-flex-gdansk (Industrial.pl, "7R City Flex Gdańsk")
8. https://warehouses.pl/ ("Strona główna - Warehouses.pl")
9. https://warehouses.pl/magazyny/do-wynajecia/ ("Magazyny na wynajem - Warehouses.pl")
10. https://warehouses.pl/regulamin ("Warehouses.pl Regulamin")
11. https://www.savills.pl/ (Savills Polska, home page)
12. https://warehousemarket.pl/ ("Hale magazynowe, magazyny i magazyn do wynajęcia ... warehousemarket.pl")
13. https://warehousemarket.pl/wszystkie-magazyny ("Magazyny na wynajem na terenie całej Polski | Warehousemarket.pl")
14. https://warehousemarket.pl/magazyny/mazowieckie/hillwood-grodzisk-mazowiecki ("Hillwood Grodzisk Mazowiecki - powierzchnia magazynowa do wynajęcia | Warehousemarket.pl")
15. https://www.knightfrank.com.pl/ (Knight Frank Polska, home page)
16. https://spacefinder.pl/magazyny-do-wynajecia/ ("Magazyny - SpaceFinder.pl")
17. https://spacefinder.pl/kontakt/ ("Kontakt - SpaceFinder.pl")
18. https://spacefinder.pl/magazyny-do-wynajecia/mazowieckie/pass/p3-blonie/224/ ("P3 Błonie - Mazowieckie - Magazyny do wynajęcia | SpaceFinder.pl")
19. https://www.axiimmo.com/en/warehouse-space/ (AXI IMMO, "Logistics, warehouses, halls, factories for lease in Poland")
20. https://www.axiimmo.com/en/warehouse-space/panattoni-park-poznan-east-gate-warehouse-east-of-poznan-mp11830 (AXI IMMO, "Panattoni Park Poznań East Gate")
21. https://polskamagazyny.pl/ (Polska Magazyny, home page)
22. https://polskamagazyny.pl/magazyny-do-wynajecia/ ("Magazyny na wynajem, hale magazynowe | Polska Magazyny")
23. https://polskamagazyny.pl/newmark-polska/ ("Poznaj Newmark Polska | Polska Magazyny")
24. https://www.otodom.pl/pl/wyniki/wynajem/haleimagazyny/cala-polska ("Hale i magazyny na wynajem: w całej Polsce | Otodom.pl")
25. https://www.otodom.pl/pl/oferta/hala-magazynowa-3900m2-ID4A2AV ("3 900 m², hala/magazyn na wynajem - Raszyn ... www.otodom.pl")
26. https://www.otodom.pl/pl/cennik (Otodom, price list)
27. https://www.olx.pl/nieruchomosci/hale-magazyny/wynajem/ (OLX, "Hale i Magazyny", rental)
28. https://www.domiporta.pl/magazyn/wynajme ("Magazyny na wynajem - Domiporta.pl")
29. https://www.morizon.pl/do-wynajecia/komercyjne/ ("Nieruchomości komercyjne do wynajęcia | Morizon")
30. https://tabelaofert.pl/wynajem/magazyny (Tabelaofert.pl, warehouses for rent)
31. https://www.nieruchomosci-online.pl/szukaj.html ("Wyszukiwarka nieruchomości - Szukaj ogłoszeń w serwisie Nieruchomości Online")
32. https://panattonieurope.com/pl-pl/znajdz-nieruchomosc ("Powierzchnie magazynowe, parki logistyczne, magazyny BTS")
33. https://panattonieurope.com/pl-pl/znajdz-nieruchomosci/panattoni-park-warsaw-west-iv ("Panattoni Park Warsaw West IV")
34. https://7rsa.pl/ ("Deweloper Magazynowy. Magazyny do Wynajęcia w Polsce - 7R")
35. https://www.7rsa.pl/warehouses/7r-park-kielce/ ("7R Park Kielce - 7R")
36. https://www.hillwood.pl/nieruchomosci-lista/ ("Hale magazynowe na wynajem | Centra magazynowe - Hillwood Polska")
37. https://www.hillwood.pl/nieruchomosci/hillwood-ruda-slaska-ii/ ("Hillwood Ruda Śląska II - Hillwood Polska")
38. https://ctp.eu/pl/industrial-warehouse-office-finder/poland/ ("Polska - Deweloper i zarządca nieruchomości komercyjnych")
39. https://accolade.eu/pl/lease/ (Accolade, "Lease with us")
40. https://accolade.eu/pl ("Accolade | Zainwestuj z nami w nieruchomości przemysłowe")
41. https://www.logicor.eu/en/eu/properties ("Our Properties - Property Search – Logicor")
42. https://mlpgroup.com/parks/mlp-lodz/ ("MLP Łódź - MLP Group S.A.")
43. https://www.p3parks.com/our-locations ("Property Finder | P3 Logistic Parks")
44. https://eu.glp.com/ (redirects to https://marqlogistics.com/, "Marq Logistics - The new standard in global logistics real estate")
45. https://www.bureauxlocaux.com/ ("Tout l'immobilier d'entreprise : bureaux commerces entrepôts – BureauxLocaux.com")
46. https://www.bureauxlocaux.com/qui-sommes-nous ("Qui sommes-nous ? - BureauxLocaux.com")
47. https://www.bureauxlocaux.com/immobilier-d-entreprise/annonces/location-entrepots ("Location Entrepôt, Local d'activités, Hangar à louer - BureauxLocaux.com")
48. https://www.onlinemarketplaces.com/articles/costar-rebrands-realla-to-loopnet-in-the-uk/ ("CoStar Rebrands Realla To LoopNet In The UK | Online Marketplaces", dated 2022-11-08)
49. https://www.immobilienscout24.de/gewerbe.html ("Gewerbeimmobilien mieten, kaufen, pachten, inserieren")
50. https://www.immobilienscout24.de/anbieten/gewerbe-vermieten.html ("Gewerbe vermieten & Anzeige schalten | ImmoScout24")
51. https://www.logivest.de/ ("Logistikimmobilien, Lagerflächen und Gewerbegrundstücke - Logivest.de")
52. https://www.logivest.de/immobiliensuche ("Logistikimmobilien in Deutschland - Logivest.de")
53. https://www.immoweb.be/en/search/industrial-premises/for-rent ("2,369 INDUSTRIAL PREMISES for rent in Belgium - Immoweb")
54. https://www.sreality.cz/hledani/pronajem/komercni/sklady ("Pronájem skladového prostoru Česká republika • Sreality.cz")
55. https://www.stockspots.eu/ (Stockspots, home page)
56. https://www.waredock.com/ ("Waredock: eCommerce Fulfilment & 3PL Warehouses in Europe")
57. https://warehousing1.com/ ("Warehousing1 | Fulfillment, made simple.")
58. https://spacefill.com/fr/ ("Spacefill, orchestration agentique de la chaîne logistique")
59. https://www2.reddplatform.com/en/ ("REDD")
60. https://www2.reddplatform.com/cennik/en/ ("Pricing - REDD | Real Estate Digital Data")
61. https://www2.reddplatform.com/en/reports/ ("Reports - REDD")
62. https://spacefinder.pl/raporty/ ("Raporty - SpaceFinder.pl")
63. https://warehousemarket.pl/wiadomosci/raporty ("Wiadomości i raporty z rynku powierzchni magazynowych ... warehousemarket.pl")
64. https://polskamagazyny.pl/baza-wiedzy ("Baza wiedzy | Polska Magazyny")
65. https://www.axiimmo.com/en/reports/ ("Market research, reports, analysis – AXI IMMO")
66. https://www.fundainbusiness.nl/ (funda in business; bot-check page, menu only)
