# Units API

Keeps an Owner's offers current from the Owner's own system (WMS, CRM, ERP). The Owner's system sends the current state of its Units; AwareRental adds new Units, updates labelled ones and recalculates each Property's available area and smallest Unit, exactly as a confirmed file import does.

The API is push-only: AwareRental never calls the Owner's system.

## Authentication

1. Sign in to the Owner panel and open **Źródła danych** (`/panel/zrodla-danych`), card **API lub CRM**.
2. Click **Połącz**. The key (`ar_` followed by 43 characters) is shown **once**. Copy it into your system; AwareRental stores only its SHA-256 hash and cannot show it again.
3. Send it in every request: `Authorization: Bearer ar_YOUR_KEY`.

- **Rotation:** **Wygeneruj nowy klucz** creates a new key and switches off the old one at once. An Owner has at most one active key.
- **Revocation:** **Rozłącz** switches the key off. Requests with it get `401`.
- The card shows the key's first 8 characters and when it was last used (updated at most once a minute).

A key acts only for its Owner: it can read and change only that Owner's Properties and Units.

## Endpoint

`POST /api/v1/units`

Headers:

| Header | Value |
|---|---|
| `Authorization` | `Bearer ar_YOUR_KEY` |
| `Content-Type` | `application/json` |

Body: a JSON object with a `units` list of 1 to 5 000 objects.

### Unit fields

| Field | Required | Type | Meaning |
|---|---|---|---|
| `property` | yes | string | The name of one of your Properties, as in the panel. Compared ignoring case and surrounding spaces. |
| `unit` | no | string | The Unit's label (e.g. `A1`), up to 40 characters. |
| `area_m2` | yes | integer or numeric string | Area in m², a whole number above 0 (`2380`, `"2 380"`, `2380.0`). |
| `status` | yes | string | `available`, `negotiating`, `leased` or `in_preparation`. The Polish words `Dostępne`, `W negocjacjach`, `Wynajęte`, `W przygotowaniu` are accepted too (any case). |
| `tenant` | no | string or `null` | The tenant's name, up to 160 characters. |
| `lease_end` | no | string or `null` | End of lease as text: `"YYYY-MM"`, `"MM.YYYY"`, `"YYYY-MM-DD"` or `"DD.MM.YYYY"`; only the month and year are kept. A JSON number (such as an Excel serial date) is refused as `invalid_lease_end`. |
| `base_rent` | no | number or string | The Property's base rent in €/m²/month (`4.5`, `"4,50"`). The last one given for a Property wins. |

Leaving out `tenant` or `lease_end` leaves the stored value as it is; sending `null` or `""` clears it. A missing `base_rent` leaves the rent unchanged. Any field whose value is an object, a list or a boolean is a row error.

### Matching rules

- **Property:** by name among **your own** Properties only. A name that none of your Properties has is `property_not_found`, even if another Owner has it.
- **Unit:** by `unit` label within that Property, ignoring case and surrounding spaces. A label that exists is **updated**; a new label is **added**.
- A unit **without a label is always added** as a new Unit.
- The same label twice in one call for the same Property: the second is `duplicate_unit`.

**Idempotency:** always send labels. Then sending the same list again changes nothing new; without labels every call adds Units again.

Valid units are applied and invalid ones are skipped, in one transaction. A call that added or changed something appears in the panel's import history with the source **API**.

## Example

```sh
curl -X POST https://awarerental.example/api/v1/units \
  -H "Authorization: Bearer ar_YOUR_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "units": [
      {"property": "Park Łódź", "unit": "A1", "area_m2": 1200, "status": "leased"},
      {"property": "Park Łódź", "unit": "A2", "area_m2": "2380", "status": "available", "base_rent": "4.50"},
      {"property": "Park Łódź", "unit": "A3", "area_m2": 900, "status": "unknown"}
    ]
  }'
```

Response `200` (taken from the test suite, where `A1` already existed):

```json
{
  "added": 1,
  "changed": 1,
  "errors": [
    {"index": 2, "code": "unknown_status", "message": "nieznany status modułu."}
  ]
}
```

- `added`, `changed`: how many Units were added and updated.
- `errors`: the skipped units. `index` is the 0-based position in your `units` list, `code` is stable for your system to act on, `message` is the Polish text shown to the Owner.

## Errors

Every error body has the same shape:

```json
{"error": {"code": "unauthorized", "message": "Missing or invalid API key."}}
```

### Request errors

| Status | `code` | Meaning |
|---|---|---|
| 401 | `unauthorized` | No `Authorization` header, not `Bearer`, or the key is unknown or switched off. The same answer for every case; the response has `www-authenticate: Bearer`. |
| 422 | `invalid_request` | The body is not an object with a `units` list of 1 to 5 000 items. |
| 415 | `unsupported_media_type` | The body is not sent as `application/json`. |
| 406 | `not_acceptable` | The `Accept` header does not allow a JSON response. Send `Accept: application/json` or leave it out. |
| 413 | `request_entity_too_large` | The body is over 2 MB. |
| 400 | `bad_request` | The body is not valid JSON. |
| 404 | `not_found` | No such endpoint. |
| 500 | `internal_server_error` | Something failed on our side; nothing was saved. Try again. |

### Unit errors (in `errors`, status 200)

| `code` | Meaning |
|---|---|
| `missing_property` | `property` is missing or empty. |
| `invalid_property` | `property` is not a string. |
| `property_not_found` | None of your Properties has this name. |
| `ambiguous_property` | Several of your Properties have this name; rename one in the panel. |
| `missing_area` | `area_m2` is missing or empty. |
| `invalid_area` | `area_m2` is not a whole number above 0 (or too large). |
| `missing_status` | `status` is missing or empty. |
| `unknown_status` | `status` is not one of the accepted values. |
| `invalid_label` | `unit` is not a string or is longer than 40 characters. |
| `duplicate_unit` | The same `unit` label for the same Property appeared earlier in this call. |
| `invalid_tenant` | `tenant` is not a string or is longer than 160 characters. |
| `invalid_lease_end` | `lease_end` is not text in one of the formats above (a JSON number is refused too), or is not a real month. |
| `invalid_rent` | `base_rent` is not a number within the allowed range. |
| `invalid_unit` | The item in `units` is not an object. |

## Limits

- 1 to 5 000 units per call.
- 2 MB request body.
- No rate limit yet; send changes in batches rather than one call per Unit.
