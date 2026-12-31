# Decision log

Short records of why things are as they are. Newest last. Add a row per decision.

| # | Decision | Reason / consequence |
|---|---|---|
| 1 | Lightweight workspace (`repos.txt` + `./ws`) instead of a monorepo | Each repo keeps history, CI, releases; no merge of histories. |
| 2 | One PR per repo, same branch name, merge in `repos.txt` order | Cross-repo changes are linked by branch name; infrastructure first. |
| 3 | Never push to `main`; PR + merge gate only (FAB-213) | `main` has no branch protection; the rule is enforced by process. |
| 4 | No shared model library; each service owns its JPA entities | Services build independently. Cost: schema changes must be mirrored. Open: shared library? |
| 5 | Hibernate `ddl-auto: update` on one shared PostgreSQL | No migration tooling; simple. Risk: no controlled migrations. |
| 6 | Configuration in a config-server with a writable `/config` volume; defaults copied with `cp -nr` | Config editable at runtime; upgrades don't overwrite edits; new defaults don't reach existing volumes. |
| 7 | External-task workers poll the engine by topic | Workers scale by replicas (`maven-analyzer`, `npm-license` run 2). |
| 8 | Business key = analysis id = folder name in the shared folder | One key links process instance, DB row and files. |
| 9 | Engine image renamed to `operaton-config-server-ready` (Operaton, Camunda 7 fork); compose service `workflow-engine`; repo still `camunda-config-server-ready` | Camunda 7 CE end of life; legacy `camunda.bpm` config block kept in the config-server for old images. |
| 10 | Java 25 / Spring Boot 4.2.x across services (FAB-213) | Uniform toolchain. `maven-cve-resolver` still Java 17 / Boot 3.2.x. |
| 11 | Docs in Markdown in the workspace, per-repo READMEs keep AsciiDoc where already present | Keep existing format (FAB-216). |

## Assumptions made when writing the docs (FAB-216)

- The BPMN deployment by the engine image is not verified here (the engine repo is not part of the task checkouts); the BPMN lives in `config-server/default-configs/camunda/`.
- Docker images were not started during the documentation work; `docker compose config` validates the compose file.

## Open points / found mismatches

- `docker-compose` tracks a `.env` file (public repo): rotate values if any were real, move to `.env.example`.
- `docker-compose.yml`: hard-coded Windows path for `filesystem-initiator`; obsolete `version:` key; `CAMUNDA_VERSION` unused; Grafana image is `grafana/grafana:main` (floating).
- `general/application.yml` contains a default DB password `example`, `camunda/application.yml` an admin `demo`/`demo`: placeholders that must be changed per deployment.
- `alexandria.initiator.<x>.cron` is configured and defaulted in all three initiators, but all use `@Scheduled(fixedRate = 24h)`; the cron setting is not used (filesystem has the cron line commented out in code).
- `alexandria-module-identification/application.yml`: second topic key is indented outside the `subscriptions` block (`npm-project-identification  :`).
- `AGENTS.md` still describes Boot 2.6 / Java 11 for some repos in the repo map; verify against `pom.xml`.
- Existing READMEs of GitLab-Initiator, maven-analyzer, maven-license, npm-license are UTF-16 encoded; replaced by UTF-8 AsciiDoc in FAB-216.
- `mvnw` is stored with mode 100644 in all repos, so `./mvnw` and `./ws build` fail/skip on Linux/macOS clones; fix: `git update-index --chmod=+x mvnw` per repo (own PR) or let `ws` call `sh ./mvnw`.
