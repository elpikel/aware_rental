# AwareRental

@AGENTS.md

A Polish platform where companies looking for warehouse or production space find it on a map and write directly to the Property's Owner. The first version is built: the Tenant's search, Property pages and Space Requests, and the Owner panel. Overview: `README.md`. Domain language: `CONTEXT.md`. Architecture: `ARCHITECTURE.md`. Product spec: https://claude.ai/artifact/HBPpxvDV94uBd2osNUYUoG

## Commands

- `mix setup` - install deps, create and migrate the DB, load the example data, build assets
- `mix phx.server` - run the app at http://localhost:4000
- `mix test` - run all tests
- `mix test path/to/test.exs:LINE` - run one test
- `mix precommit` - compile with warnings as errors, unlock unused deps, format, test

## Work tracking

No issue tracker: tasks are local, with plans and working docs in `.claude/work/<slug>/` (git-ignored). Flow: `/brainstorm` → review → `/implement` (uncommitted, may run on `main`) → review → "yes, commit". See `.claude/README.md`; repo settings in `.claude/project.md`.

## Domain docs

Single-context layout: one `CONTEXT.md` + `docs/adr/` at the repo root.
