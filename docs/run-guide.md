# Run guide (docker-compose)

The run guide moved to the documentation site so it is maintained in one place:

- **[Quickstart: docker-compose](https://projectalexandria.github.io/quickstart/)**: prerequisites, passwords, start, "you're done when" check.
- **[Deploy on Kubernetes](https://projectalexandria.github.io/kubernetes/)**: Helm chart, tested on kind.
- **[Your first analysis](https://projectalexandria.github.io/first-analysis/)**
- **[Configuration reference](https://projectalexandria.github.io/understand/configuration/)**: `.env`, config volume, ports.
- **[Troubleshooting](https://projectalexandria.github.io/operate/troubleshooting/)** and **[Stop, reset, cleanup](https://projectalexandria.github.io/operate/cleanup/)**.

In short: clone `ProjectAlexandria/docker-compose`, copy `.env.example` to `.env` and set your own passwords, run `docker compose up -d`, make the database password in the config volume match `POSTGRES_PASSWORD`, and check `http://localhost:<HTTP_PORT>/engine-rest/engine`.

If you change how the system is run (ports, variables, volumes), update the site repository
([projectalexandria.github.io](https://github.com/ProjectAlexandria/projectalexandria.github.io)) in the same change set.
