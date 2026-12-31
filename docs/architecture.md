# Architecture

Alexandria analyses source projects (dependencies, licenses, Dockerfiles). It is a set
of small Spring Boot services around a BPMN workflow engine. There is no shared Maven
library: services are coupled only by the engine topics and process variables, the
PostgreSQL schema, the shared folder and the configuration.

## Components

```mermaid
flowchart LR
  subgraph Initiators
    FS[filesystem-initiator]
    GH[github-initiator]
    GL[gitlab-initiator]
  end
  CFG[config-server :8080]
  WE["workflow-engine (Operaton / Camunda 7 REST)"]
  subgraph Workers["External-task workers"]
    MI[module-identification]
    DA[dockerfile-analyzer]
    MA[maven-analyzer]
    ML[maven-license]
    NA[npm-analyzer]
    NL[npm-license]
    CL[cleanup]
  end
  DB[(PostgreSQL)]
  VOL[/alexandriadata volume/]
  Initiators -- start process --> WE
  Workers -- poll topics --> WE
  Initiators -- write project files --> VOL
  Workers -- read / delete --> VOL
  Initiators --> DB
  Workers --> DB
  WE --> DB
  CFG -. config .-> Initiators
  CFG -. config .-> Workers
  CFG -. config .-> WE
```

| Service (compose name) | Repo | Role |
|---|---|---|
| `loadbalancer` | Traefik image | Entry point: HTTP, Postgres (TCP) and SFTP (TCP). |
| `config-server` | `config-server` | Spring Cloud Config (native). Serves YAML to all other services. Internal only, port 8080. |
| `workflow-engine` | `camunda-config-server-ready` (image `operaton-config-server-ready`) | BPMN engine with web apps and REST API. |
| `filesystem-initiator`, `github-initiator`, `gitlab-initiator` | same names | Register project, version and analysis in the DB, copy/clone the sources, start a process instance. |
| `module-identification` | same | Finds Maven modules and npm projects. |
| `dockerfile-analyzer`, `maven-analyzer`, `npm-analyzer` | same | Analysers. |
| `maven-license`, `npm-license` | same | License enrichment. |
| `cleanup` | same | Last step: deletes the working folder, marks the analysis as the latest of its version. |
| `db` | postgres image | The shared PostgreSQL database `postgres`. |
| `sftp` | openssh-server image | SFTP access to the shared volume. |
| `grafana` | Grafana image | Dashboards on the shared database. |
| – | `maven-cve-resolver` | New, in specification (spec 001). **Not** in the compose file yet. |

## Process flow

1. An **initiator** runs once shortly after start (`initialDelay` 100 ms) and then every
   24 h (`fixedRate`). For each configured source it finds or creates `source`, `project`
   and `version` rows and creates an `analysis` row.
2. It puts the project files into `/alexandriadata/<analysis-id>` (filesystem: copy;
   GitHub/GitLab: JGit clone of one branch per version).
3. It starts a process instance with `POST <engine>/process-definition/key/<key>/start`.
   **Business key = analysis id.** String variables: `project_identifier`, `version_name`,
   `source_type`, `source_name`, `path` (the analysis folder). The key is
   `alexandria.process-definition-key` (default `alexandria-default`).
4. The engine runs the BPMN `alexandria-default`
   (`config-server/default-configs/camunda/alexandria-default.bpmn`). Workers poll the
   engine for their topic, lock a task, work on `<sharedfolder>/<business-key>` and
   complete the task.

```mermaid
flowchart TD
  S((start)) --> P{parallel split}
  P --> MI[maven-module-identification]
  P --> NI[npm-project-identification]
  P --> DA[dockerfile-analysis]
  MI --> GM{"maven_module_paths.size() > 0?"}
  GM -- yes --> MA[maven-analysis] --> ML[maven-license-analysis] --> J1(( ))
  GM -- no --> J1
  NI --> GN{"npm_project_paths.size() > 0?"}
  GN -- yes --> NA[npm-analysis] --> NL[npm-license-analysis] --> J2(( ))
  GN -- no --> J2
  DA --> J{parallel join}
  J1 --> J
  J2 --> J
  J --> CL[cleanup] --> E((end))
```

### Topics

| Topic | Worker | Notes |
|---|---|---|
| `maven-module-identification` | module-identification | Sets `maven_module_paths` (looks for `pom.xml`). |
| `npm-project-identification` | module-identification | Sets `npm_project_paths` (looks for `package.json`). |
| `dockerfile-analysis` | dockerfile-analyzer | |
| `maven-analysis` | maven-analyzer | Subscribes with variable `maven_module_path`. |
| `maven-license-analysis` | maven-license | |
| `npm-analysis` | npm-analyzer | Subscribes with variable `npm_project_path`. |
| `npm-license-analysis` | npm-license | Subscribes with variable `npm_project_path`. |
| `cleanup` | cleanup | Deletes `<sharedfolder>/<business-key>`, sets `version.latest_analysis`. |

Topic names live in `@ExternalTaskSubscription` in the worker, in the subscription block of
`config-server/default-configs/alexandria-<name>/application.yml` and in the BPMN.
Change all of them together.

`maven-analyzer` and `npm-license` use `max-tasks: 1` and `lock-duration: 600000`
(10 minutes): one long task per replica at a time. Compose runs 2 replicas of
`maven-analyzer`, 2 of `npm-license`, 1 of `npm-analyzer`.

## Database

All services share one PostgreSQL database (`postgres`). **Each service declares its own
JPA entities**; Hibernate `ddl-auto: update` (in `general/application.yml`) creates and
extends the tables. A column change must be repeated in every repo that maps the table.

| Tables | Written by | Also mapped by |
|---|---|---|
| `source`, `project`, `project_metadata`, `version`, `version_metadata`, `analysis` | the three initiators | `cleanup` (`version`, `analysis`); every worker maps `analysis` |
| `docker_file`, `docker_image`, `docker_image_file` | dockerfile-analyzer | – |
| `maven_module`, `maven_distribution_management`, `maven_module_dependency`, `maven_dependency` | maven-analyzer | maven-license (`maven_module`, `maven_module_dependency`, `maven_dependency`) |
| `license`, `maven_rule` | maven-license | – |
| `npm_project`, `npm_project_dependency`, `npm_dependency` | npm-analyzer | npm-license |
| `license` | npm-license | – |
| engine tables | workflow-engine | – |

`source.id` comes from the configuration of each initiator, so ids must be unique across
initiators (sample configs: filesystem 1, GitHub 2, GitLab 3).

## Shared folder

Volume `alexandriadata` is mounted at `/alexandriadata` (`alexandria.sharedfolder`) in the
three initiators, module-identification, dockerfile-analyzer, maven-analyzer,
npm-analyzer, npm-license, cleanup and sftp. `maven-license` has no mount and uses only
the database.

```
/alexandriadata/
└── <analysis-id>/     # = business key, one folder per analysis run
    └── ...            # project files (copy or git clone)
```

Created by the initiator, deleted by `cleanup` as the last process step. The `sftp`
container (user `alexandria`) exposes the same volume.

## Configuration (config-server)

Every service gets `SPRING_CLOUD_CONFIG_URI=http://config-server:8080` and the profile
`config-server`, then imports `configserver:` (fail-fast, 10 retries with back-off).
The config-server reads the folder `/config` (a volume) with search locations
`general`, `{application}`, `{application}/{profile}`, `{application}/{profile}/{label}`.
At container start `default-configs/` is copied into `/config` **without overwriting**
(`cp -nr`): edits in the volume survive upgrades, and new defaults do not replace edited files.

```
default-configs/
├── general/application.yml          # datasource, sharedfolder, camunda-endpoint, process-definition-key, ddl-auto
├── camunda/application.yml          # engine admin user
├── camunda/alexandria-default.bpmn  # the process (example.bpmn is a sample)
└── alexandria-<service>/application.yml   # topic subscriptions, initiator sources
```

Application names are `alexandria-<service>`, for example `alexandria-maven-analyzer`.
