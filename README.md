# monorepo-workspace

Lightweight workspace for the **Project Alexandria** repos, as an alternative to a
synthetic monorepo. It holds a repo list, a small script and instructions for
coding agents. The real repos stay the source of truth, with their own CI and
releases. Concept: *"a lightweight workspace instead of a synthetic monorepo"*
(stage 1: workspace).

```
monorepo-workspace/
├── AGENTS.md    # rules, repo map and hidden couplings for coding agents
├── CLAUDE.md    # loads AGENTS.md in Claude Code
├── repos.txt    # git URLs in dependency order
├── ws           # the commands
└── repos/       # clones (git-ignored)
```

## Use

```bash
./ws setup                                   # clone missing repos, update others
./ws start feature/ABC-123 config-server maven-analyzer
# ... agent edits, builds, commits in each repo ...
./ws build config-server maven-analyzer      # ./mvnw verify, in order
./ws push feature/ABC-123                    # push repos with commits on the branch
./ws status                                  # branch / dirty / ahead-behind
```

Then open one MR/PR per repo (same branch name) and merge in `repos.txt` order.
Start your agent in this folder so it sees all of `repos/`.

## Documentation

See [`docs/`](docs/README.md): architecture overview, docker-compose run guide,
developer guide, decision log. Changes: [CHANGELOG.md](CHANGELOG.md).

## Repos

Taken from the images in `ProjectAlexandria/docker-compose`; only `ProjectAlexandria`
and `fabcelhaft` repos are included. See `repos.txt` (15 repos).

## Caution

`git clean -ffdx` in this folder deletes `repos/`, including unpushed work.
Needs: bash, git, and a JDK for `./ws build` (each repo has `./mvnw`; all repos use
Java 25 except `maven-cve-resolver`, which is still on Java 17).
