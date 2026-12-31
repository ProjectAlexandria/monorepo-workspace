# Run guide (docker-compose)

How to run the whole system from the `docker-compose` repo. All images are pulled from
`ghcr.io` (tag `main`); nothing is built locally.

## Prerequisites

- Docker Engine with the Compose plugin (`docker compose version`).
- Access to pull `ghcr.io/projectalexandria/*` and `ghcr.io/fabcelhaft/*` images.
- Enough RAM for ~16 JVM containers (several GB; the engine is limited to `-Xmx256m`, config-server to `-Xmx128m`).

## 1. Get the files

```bash
git clone https://github.com/ProjectAlexandria/docker-compose
cd docker-compose
```

## 2. Configure `.env`

Compose reads `.env` next to `docker-compose.yml`. Variables used by the compose file:

| Variable | Used for |
|---|---|
| `HTTP_PORT` | host port of the Traefik web entrypoint (all HTTP UIs/APIs) |
| `POSTGRES_PORT` | host port of PostgreSQL (through Traefik TCP) |
| `SSH_PORT` | host port of SFTP (through Traefik TCP) |
| `POSTGRES_PASSWORD` | password of the `postgres` user; also used by Grafana's data source |
| `SFTP_PASSWORD` | password of SFTP user `alexandria` |
| `GRAFANA_PASSWORD` | Grafana `admin` password |
| `TRAEFIK_VERSION` | Traefik image tag |
| `TRAEFIK_INDENT` | value of the `service` label that ties containers to this Traefik instance (any name, e.g. `alexandria`) |
| `CAMUNDA_VERSION` | present in `.env` but not referenced by `docker-compose.yml` |

> **Security:** the repo is public and currently tracks a `.env` file. Treat its values as
> defaults only: set your own passwords in a local, untracked override
> (`docker compose --env-file my.env ...`) and never commit real secrets.

Two further passwords are **not** in `.env`; they live in the config-server's files and
must be changed there (see step 4):

- `spring.datasource.password` in `general/application.yml` must equal `POSTGRES_PASSWORD`,
  otherwise every service fails to connect to the database. The default config uses a placeholder (`example`).
- The engine web login is `camunda.bpm.admin-user` / `operaton.bpm.admin-user` in `camunda/application.yml` (default `demo`/`demo`).

## 3. Start

```bash
docker compose --env-file my.env up -d      # or just `docker compose up -d` with .env
docker compose ps
```

Start order is handled by `depends_on` (config-server → db → engine → workers), but the
services need a while: workers retry fetching their config up to 10 times (5 s start, factor 1.5).
`docker compose logs -f workflow-engine` shows when the engine is up.

**Filesystem initiator volume:** the compose file mounts a hard-coded Windows folder
(`C:/Users/.../projectAlexandria`) as `/projects`. On any other machine change it to a
folder with projects (each sub-folder = one project) or remove the mount.

## 4. Configure sources and passwords

The config files are in the `config` volume (copied from the image on first start; see
[architecture](architecture.md#configuration-config-server)). Edit them, then restart the
affected service:

```bash
docker compose exec config-server sh          # files are under /config
# or copy them out/in: docker cp
```

- `general/application.yml`: datasource password (see above).
- `alexandria-github-initiator/application.yml`: `organization`, `accessUsername`, `accessToken` (use a token with read access only).
- `alexandria-gitlab-initiator/application.yml`: `url`, `group-id`, `accessUsername`, `accessToken`.
- `alexandria-filesystem-initiator/application.yml`: `sources[n].path` (container path, default `/projects`).

Initiators start an analysis once shortly after (re)start and then every 24 h. Restart
an initiator to trigger a run: `docker compose restart github-initiator`.

## 5. Verify

Replace `$HTTP_PORT` with your value.

| Check | How |
|---|---|
| All containers running | `docker compose ps` (no restart loops) |
| Engine up | open `http://localhost:$HTTP_PORT/operaton/app/welcome/default/` (or `/camunda/...`), log in; `curl http://localhost:$HTTP_PORT/engine-rest/engine` lists the engine |
| Process deployed | `curl http://localhost:$HTTP_PORT/engine-rest/process-definition/key/alexandria-default` should return the definition (expected once the engine has deployed the BPMN; not verified here) |
| Workers connected | engine cockpit → external tasks, or worker logs show no config/connection errors |
| Analysis running | an initiator log line "starting analysis"; a new process instance of `alexandria-default` appears; the folder `/alexandriadata/<id>` exists while it runs |
| Results | tables exist in PostgreSQL, e.g. `docker compose exec db psql -U postgres -c '\dt'` |

## Ports and URLs

Only Traefik publishes ports. Inside the network Traefik listens on 8080 (web), 5432 (db), 2222 (sftp).

| What | Host port | Path / protocol |
|---|---|---|
| Workflow engine UI and REST | `HTTP_PORT` | `/operaton`, `/camunda`, `/engine-rest` |
| Grafana | `HTTP_PORT` | `/grafana` |
| Traefik API/dashboard | `HTTP_PORT` | `/api`, `/dashboard` |
| PostgreSQL | `POSTGRES_PORT` | TCP, user `postgres`, database `postgres` |
| SFTP | `SSH_PORT` | TCP, user `alexandria` |
| config-server | not published | `http://config-server:8080` inside the network |

## Grafana

`http://localhost:$HTTP_PORT/grafana`, user `admin`, password `GRAFANA_PASSWORD`. The
data source *Postgres* (`db:5432`, database `postgres`, user `postgres`, password from
`POSTGRES_PASSWORD`) is provisioned from `docker-compose/grafana/provisioning/datasources/db.yml`.
No dashboards are provisioned; build them on the tables listed in [architecture](architecture.md#database).

## Stop / reset

```bash
docker compose down        # keeps volumes (config, db, alexandriadata, grafana_data)
docker compose down -v     # DELETES all data and edited configuration
```

## Troubleshooting

- A worker restarts in a loop: config-server not reachable, or wrong DB password.
- No tasks are picked up: topic or `process-definition-key` mismatch between BPMN and the worker's config.
- Initiator logs a `Wrong source`: the `source.id` already exists with another type; use a unique `id`.
- `docker compose` warns that `version` is obsolete: harmless.
