# AwareRental

A Polish platform where companies looking for warehouse or production space find it on a map and write directly to the Property's Owner, instead of going through a broker. Rental only, Poland only.

Code and docs use the English terms; the interface is in Polish, so each term carries its interface word.

## Language

### People

**Tenant** (Najemca):
A company looking for warehouse or production space to rent. Uses the platform without an account.
_Avoid_: Customer, client, renter, user

**Owner** (Właściciel):
A company that develops or owns warehouse parks, lists Properties and answers Inquiries. The only role with accounts: its people sign in as Owner Users.
_Avoid_: Landlord, developer, lessor, user

**Owner User** (Konto właściciela):
A person who signs in to the panel for one Owner, with a work email and a password. The AwareRental team approves each one by hand before they can sign in (ADR-0002).
_Avoid_: Member, admin, employee

**Tenant Advisor** (Doradca najemcy):
An optional adviser a Tenant adds to their conversation with an Owner. The platform neither requires nor replaces one.
_Avoid_: Broker, agent

### Properties

**Property** (Nieruchomość):
A warehouse or production building an Owner lists, shown as one point on the map. Available now, under construction, or planned. Until its Owner publishes it, it is a Draft.
_Avoid_: Object, building, park, listing

**Draft** (Szkic):
A Property its Owner has saved but not published. Only that Owner sees it, and it needs no more than a name.
_Avoid_: Unpublished listing, sketch, work in progress

**Unit** (Moduł):
A separately rentable part of a Property, with its own area, status (leased, negotiating, available or in preparation) and optional label. A Property's available area and smallest Unit follow from its available Units.
_Avoid_: Module, bay, hall

**Building** (Budynek):
A named building of a Property with its area, written by the Owner (e.g. "Budynek A", 33 700 m²). A Property has up to eight; they are descriptive and are not Units.
_Avoid_: Hall, block, warehouse

**Distance** (Odległość):
A place near a Property and how far it is, both written by the Owner (e.g. "Autostrada A2, węzeł Pruszków", "1,5 km"). A Property has up to four; the first is one of its key facts.
_Avoid_: Proximity, travel time, POI

**Availability Confirmation** (Dostępność potwierdzona):
The date on which an Owner last confirmed that a Property available now is still available, shown to Tenants on the Property page. Publishing such a Property sets it.
_Avoid_: Refresh, verification, last update

**Voivodeship** (Województwo):
One of Poland's 16 voivodeships; every published Property is in exactly one, following from its address (ADR-0001).
_Avoid_: Market, region, location

### Conversations

**Inquiry** (Zapytanie):
A Tenant's request to an Owner about one Property: sent from that Property's page (a message or a visit request), or created when a Space Request matches one of the Owner's Properties. It carries the Tenant's opening message and the Owner's replies.
_Avoid_: Lead, message, request

**Space Request** (Zapotrzebowanie):
A Tenant's description of the space they need (a Voivodeship or all of Poland, area, move-in date, requirements), not tied to one Property. When stored, it becomes one Inquiry for each Owner with a matching published Property.
_Avoid_: Brief, tender, RFP

**Demand** (Popyt):
What Tenants are looking for, as shares of the Space Requests from a chosen period by Voivodeship, area band, move-in date and requirement. Shown to Owners only, and only once the selection holds at least five Space Requests.
_Avoid_: Market data, trends, analytics

**Call Request** (Prośba o rozmowę):
A request, sent from the For owners page, for the AwareRental team to phone someone considering an account. It carries the company, name, email and phone, and creates neither an Owner nor an Owner User.
_Avoid_: Callback, contact form

### Data sources

**Import** (Import):
One recorded update of an Owner's Units from outside the panel's forms: a confirmed CSV or Excel file, or one call to the Units API. It keeps the source and the counts of Units added, Units changed and rows with errors.
_Avoid_: Sync, upload, feed

**API Key** (Klucz dostępu):
The secret an Owner's own system sends to change that Owner's Units through the API. An Owner has at most one active key; it is shown once and can be replaced or switched off.
_Avoid_: Password, credential, login
