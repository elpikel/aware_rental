---
status: accepted
---

# Voivodeships instead of regional markets

The specification divides Poland into 11 regional warehouse markets ("Warszawa i okolice", "Górny Śląsk"…), the way brokers report. We locate every Property by one of Poland's 16 voivodeships instead: a voivodeship follows from the address, so nobody has to judge which market a town belongs to, and Tenants already know the names.

## Consequences

- The location lists in the designs (Search, Space Request, Add a Property, Demand) show 16 voivodeships, not the 11 markets drawn.
- Broker market figures (vacancy, base rents) are published per market, not per voivodeship. The "Rynek i poradniki" page needs a source that reports per voivodeship, or a mapping; this is part of open decision 5 in `docs/user-stories.md`.
