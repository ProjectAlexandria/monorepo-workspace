# Project Alexandria documentation

| Document | For whom | Content |
|---|---|---|
| [architecture.md](architecture.md) | maintainers | short summary with links to the site, plus contributor notes (couplings) |
| [run-guide.md](run-guide.md) | operators | pointer to the [documentation site](https://projectalexandria.github.io/) (quickstart, Kubernetes, configuration) |
| [developer-guide.md](developer-guide.md) | developers | the `./ws` workflow, building with Java 25, PR-only rule, merge order |
| [decision-log.md](decision-log.md) | maintainers | why things are the way they are, open points |
| [../CHANGELOG.md](../CHANGELOG.md) | everyone | changes to this workspace repo |

User-facing docs (run, deploy, architecture, configuration) are on the [documentation site](https://projectalexandria.github.io/). Each service repo has its own README (purpose, topic, configuration, build, tests).
The facts here were checked against the code and config on `main` of each repo
(December 2026). If you change a topic, table, config key or port, update the
document in the same change.
