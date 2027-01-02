# Project Alexandria workspace

This repo holds no product code. `./ws setup` clones the Project Alexandria repos
into `repos/`; start your agent here so it sees all of them. Each repo keeps its
own history, CI and releases. Only repos from `ProjectAlexandria` and `fabcelhaft`
belong here (list: `repos.txt`).

## Rules

- **Branch name is the link.** A change spanning repos uses the same branch name in
  each (`./ws start feature/ABC-123 config-server maven-analyzer`).
- **Commit and push per repo.** Never commit inside the workspace repo for product
  changes. Use `./ws push <branch>`; open one MR/PR per repo and link them.
- **Merge in `repos.txt` order** (infrastructure first, consumers after).
- **Make changes backward compatible** where possible: merges are not atomic, and
  services are deployed independently.
- **Find affected repos before editing.** Grep all of `repos/` for the topic name,
  table/entity, config key or process variable you change (see "Couplings").
- **Never push to `main` directly.** `main` has no branch protection, so nothing stops
  you: always use a feature branch + PR, merge only via the review/merge gate, and
  never force-push `main`. Do not delete branches.
- Build with `./ws build <repo>` (runs `./mvnw -B -ntp verify` in that repo).
- Do not run `git clean -ffdx` in the workspace root: it deletes `repos/`,
  including unpushed work.

## What the system does

Alexandria analyses source projects. An **initiator** registers a project and starts
a Camunda process (key from config, default BPMN in
`repos/config-server/default-configs/camunda/alexandria-default.bpmn`). The process
calls **external-task workers** (identification, analyzers, licenses, cleanup) by
topic. Workers share files via the volume `/alexandriadata/<business-key>` and write
results to one shared PostgreSQL. All services read config from the **config-server**
(`SPRING_CLOUD_CONFIG_URI`, profile `config-server`). Deployment: `docker-compose`.

## Repo map

All Maven + Spring Boot, wrapper `./mvnw`. Kotlin unless noted (`module-identification` and `maven-cve-resolver` are Java). All services: Spring Boot 4.2.1,
Java 25, Spring Cloud 2026.0.1; workers use the Camunda external-task client 7.24.0.
Exception: `maven-cve-resolver` (Boot 3.2.4, Java 17, Spring Cloud 2023.0.1; being
reworked). None depends on another at build time (no shared Maven library).

| Repo | Role | Camunda topic / interface | Notes |
|---|---|---|---|
| `docker-compose` | Deployment: Traefik, Grafana, SFTP, Postgres, all services as `ghcr.io/...:main` images | – | `docker-compose.yml`, `.env.example` (copy to `.env`), `docker-compose/grafana/provisioning`. `filesystem-initiator` mounts `PROJECTS_PATH` (default `./projects`). Adding/renaming a service or a port means editing this repo too. |
| `config-server` | Spring Cloud Config; serves `default-configs/` (per-service `alexandria-<name>` dirs, `general/application.yml`, `camunda/*.bpmn`) | Config API `:8080` | `general/application.yml` sets `alexandria.sharedfolder=/alexandriadata`, datasource, `ddl-auto: update`. A new service usually needs a config dir here. |
| `operaton-config-server-ready` (fabcelhaft; formerly `camunda-config-server-ready`, GitHub redirects the old URL) | Operaton 2.2.3 engine (Camunda 7 fork; webapp + REST) pulling config from config-server; compose service `workflow-engine` | `/operaton`, `/camunda`, `/engine-rest` (Traefik) | Java, Boot 4.2.1, Java 25. Image `ghcr.io/fabcelhaft/operaton-config-server-ready:main`. |
| `filesystem-initiator` | Starts analyses for projects found in a mounted folder | starts process via Camunda REST client | Feign + `camunda-rest-client-spring-boot-starter`. |
| `github-initiator` | Starts analyses for GitHub repos (clones with JGit) | starts process by key | `org.kohsuke:github-api`. |
| `gitlab-initiator` | Starts analyses for GitLab projects (clones with JGit) | starts process by key | `gitlab4j-api`. |
| `module-identification` | Finds Maven modules in checked-out project | `maven-module-identification`, `npm-project-identification` | |
| `dockerfile-analyzer` | Finds and analyses Dockerfiles; writes `docker_file`, `docker_image`, `docker_image_file` | `dockerfile-analysis` | Needs `alexandria.sharedfolder`, business key = subfolder. |
| `maven-analyzer` | Analyses Maven POMs and dependencies (dom4j/jaxen) | `maven-analysis` | Compose runs 2 replicas. |
| `npm-analyzer` | Analyses npm projects | `npm-analysis` | Has `Dockerfile-debug`. |
| `maven-license` | License analysis for Maven deps | `maven-license-analysis` | Reads from DB, no shared folder mount. |
| `npm-license` | License analysis for npm deps | `npm-license-analysis` | Compose runs 2 replicas. Has `Dockerfile-debug`, `example.json`. |
| `maven-cve-resolver` | CVE resolution for Maven dependencies (status: being finished, not yet in `docker-compose`) | not yet wired | Boot 3.2.4, Java 17 (differs from the rest; being reworked). |
| `cleanup` | Removes analysis data from the shared folder | `cleanup` | Last step of the process. |
| `projectalexandria.github.io` | Documentation site (quickstart, architecture, configuration, Kubernetes) | – | User-facing docs live here; update it when ports, variables or volumes change. |

Dependency order (what `repos.txt` encodes): docker-compose, config-server,
camunda engine, initiators, module-identification, analyzers, licenses, maven-cve-resolver, cleanup, documentation site.

## Couplings that do not show up in the build

Check all repos when you change any of these:

1. **Camunda topics and process variables.** Topic names live in
   `@ExternalTaskSubscription("...")` in each worker and in the BPMN in
   `config-server/default-configs/camunda/`. Initiators set the process variables.
2. **Database schema.** There is no shared model library. Each service declares its
   own `@Entity` classes against the same PostgreSQL with `ddl-auto: update`
   (set in `config-server/default-configs/general/application.yml`). A column or
   table change must be mirrored in every service using it.
3. **Shared folder layout** `/alexandriadata/<business-key>/...` used by initiators,
   analyzers and `cleanup`.
4. **Configuration keys.** Per-service config in `config-server/default-configs/alexandria-<name>/`
   and `general/`; compose passes `SPRING_CLOUD_CONFIG_URI` and profile.
5. **Deployment.** Service names, images, ports, volumes, Traefik labels in `docker-compose`.

## Maintaining this file

The map is written by hand and can go stale. When you add a repo, a topic or a
coupling, update this file and `repos.txt` in the same change (branch in the
workspace repo as usual). Open points: confirm GitHub-only CI (stage 2 of the
concept), and whether the entity duplication should become a shared library.
