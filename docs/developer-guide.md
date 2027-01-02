# Developer guide

## Set-up

Needs bash, git, `gh` (for PRs) and a **JDK 25** (`java -version`). Every repo has the Maven wrapper
(`mvnw`); no Maven install is required. The wrapper is committed **without** the executable bit (mode 100644): on Linux/macOS call `sh ./mvnw ...` or `chmod +x mvnw` locally (do not commit the mode change without agreeing it). `./ws build` only builds repos where `mvnw` is executable. All repos use Java 25 and Spring Boot 4.2.x
(Kotlin), except `maven-cve-resolver` (Java 17, Spring Boot 3.2.x, new and in
specification) and `module-identification` (Java source, Boot 4.2.x, Java 25).
`docker-compose` has no code.

```bash
git clone https://github.com/ProjectAlexandria/monorepo-workspace && cd monorepo-workspace
./ws setup          # clone missing repos to repos/, fast-forward the others
./ws list           # repos in dependency order
./ws status         # branch / dirty / ahead-behind per repo
```

`repos/` is git-ignored. `git clean -ffdx` in the workspace deletes it, including unpushed work.

## Workflow for a change

1. `./ws start feature/ABC-123 config-server maven-analyzer`: creates the **same branch** in each listed repo.
2. Find affected repos before editing: grep all of `repos/` for the topic, table,
   config key or process variable ([couplings](../AGENTS.md#couplings-that-do-not-show-up-in-the-build) and [architecture](architecture.md)).
3. Edit, then `./ws build config-server maven-analyzer` (runs `./mvnw -B -ntp verify` per repo, in `repos.txt` order). With Java 25 the
   Docker images build the same way (`maven:3-eclipse-temurin-25`).
4. Commit in each repo (not in the workspace repo).
5. `./ws push feature/ABC-123` pushes each repo that has commits on the branch.
6. Open **one PR per repo**, same branch name, and link the PRs.

## Rules

- **PR only.** Never push to `main`; `main` has no branch protection, so nothing stops you.
  Never force-push `main`, do not delete branches. Merge only through the review/merge gate.
- **Merge order** = `repos.txt` order: docker-compose, config-server, camunda engine, initiators,
  module-identification, analysers, licenses, maven-cve-resolver, cleanup, documentation site.
  Infrastructure first, consumers after.
- **Backward compatible changes.** Merges are not atomic and services deploy independently:
  add the column/topic/key first, switch consumers later, remove last.
- Never commit secrets or real hostnames; sample configs use placeholders.

## Tests

Most repos have no tests yet. Tests exist in `config-server` (context load),
`module-identification` (`DefiningObjectFinderTest`) and `maven-cve-resolver` (context load).
`./ws build` runs them as part of `verify`. When you add behaviour, add a test in the same PR.

## Changing something that crosses repos

| Change | Touch |
|---|---|
| New/renamed topic | worker `@ExternalTaskSubscription`, `config-server/.../alexandria-<name>/application.yml`, BPMN, [architecture](architecture.md) |
| New table or column | entity in **every** service that maps the table (no shared library) |
| New service | repo + `config-server` config dir + `docker-compose` service + `repos.txt` + AGENTS.md map + docs |
| Config key | service code, `config-server` default, service README |
| Shared folder layout | initiators, analysers, `cleanup` |

## Docs and changelog

Update `docs/` and the service README with the code change. Each repo keeps a
`CHANGELOG.md` ([Keep a Changelog](https://keepachangelog.com/)); add an `Unreleased` entry per user-visible change.
