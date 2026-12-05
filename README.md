# AwareRental

A Polish platform where companies looking for warehouse or production space find it on a map and write directly to the Property's Owner, with no broker in between. Owners list Properties, confirm availability, answer Inquiries and see demand. Rental only; Poland only; the interface is in Polish.

Nothing is built yet: this is a fresh Phoenix app. The product spec (pages, filters, actions, open decisions) is the [AwareRental specification](https://claude.ai/artifact/HBPpxvDV94uBd2osNUYUoG).

## Stack

- Elixir `~> 1.17`, Phoenix 1.8, Phoenix LiveView 1.2, Bandit
- Ecto with PostgreSQL
- Tailwind CSS v4 and esbuild
- Swoosh (email), Req (HTTP)

## Setup and run

Needs Elixir, Erlang/OTP and a local PostgreSQL.

```sh
mix setup        # deps, database, assets
mix phx.server   # http://localhost:4000
```

## Configuration

Read in `config/runtime.exs`. Dev and test need none of them.

| Variable | For | Without it |
|---|---|---|
| `DATABASE_URL` | Production database | Prod fails to start |
| `SECRET_KEY_BASE` | Signing cookies and sessions | Prod fails to start |
| `PHX_HOST` | Public host in generated URLs | `example.com` |
| `PORT` | HTTP port | `4000` |
| `PHX_SERVER` | Starts the endpoint in a release | The release serves nothing |
| `POOL_SIZE` | Database pool size | `10` |
| `ECTO_IPV6` | Connect to the database over IPv6 | IPv4 |
| `DNS_CLUSTER_QUERY` | Node discovery for clustering | No clustering |

## Tests and checks

```sh
mix test                          # all tests
mix test path/to/test.exs:LINE    # one test
mix precommit                     # compile with warnings as errors, unlock unused deps, format, test
```

## Docs

- [CONTEXT.md](CONTEXT.md): the domain language
- [docs/user-stories.md](docs/user-stories.md): the first version as user stories
- [ARCHITECTURE.md](ARCHITECTURE.md): how the app is built
- [docs/adr/](docs/adr/): architecture decisions
- [docs/MEMORY.md](docs/MEMORY.md): decision log
- [.claude/README.md](.claude/README.md): the Claude workflow
