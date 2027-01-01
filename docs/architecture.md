# Architecture

Alexandria analyses source projects (dependencies, licenses, Dockerfiles). It is a set of
small Spring Boot services around a BPMN workflow engine: initiators start a process,
workers pull tasks by topic, and everyone shares one PostgreSQL database, one folder
(`/alexandriadata`) and one configuration server.

The user-facing architecture (components, process flow, topics, tables, shared folder,
configuration layout) lives on the documentation site and is maintained there:

- [Architecture](https://projectalexandria.github.io/understand/architecture/)
- [Services](https://projectalexandria.github.io/understand/services/)
- [Configuration reference](https://projectalexandria.github.io/understand/configuration/)

## Contributor notes (not on the site)

- **No shared library.** Services are coupled only through engine topics and process
  variables, the PostgreSQL schema, the shared folder and the configuration.
- **Topic names live in three places** and must change together: `@ExternalTaskSubscription` in the
  worker, the subscription block of `config-server/default-configs/alexandria-<name>/application.yml`
  and the BPMN (`config-server/default-configs/camunda/alexandria-default.bpmn`).
- **Each service declares its own JPA entities**; Hibernate `ddl-auto: update` (in
  `general/application.yml`) creates and extends the tables. A column change must be repeated in
  every repo that maps the table.
- **`source.id` must be unique across initiators** (sample configs: filesystem 1, GitHub 2, GitLab 3).
- The initiator `cron` setting is declared but unused; all initiators use `@Scheduled(fixedRate = 24h)`.
- `maven-cve-resolver` is in specification (spec 001) and not part of the compose file or the BPMN.
