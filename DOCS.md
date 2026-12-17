# Forgejo + Forgejo Actions (Runner) Documentation

Curated from the official Forgejo docs (checked 2026-12-17). These are the
primary, authoritative sources for running Forgejo and a Forgejo Runner via
Docker Compose.

## Best official documentation

| Topic | Link |
| --- | --- |
| **Install Forgejo with Docker** (compose example, env vars, DB options) | https://forgejo.org/docs/latest/admin/installation/docker/ |
| **Install Forgejo Runner with Docker** (OCI image + compose + DinD) | https://forgejo.org/docs/latest/admin/actions/installation/docker/ |
| **Forgejo Actions admin guide** (overview, DEFAULT_ACTIONS_URL) | https://forgejo.org/docs/latest/admin/actions/ |
| **Runner registration** (interactive UI, offline CLI registration) | https://forgejo.org/docs/latest/admin/actions/registration/ |
| **Runner configuration** (labels, `runs-on`, cache, config reference) | https://forgejo.org/docs/latest/admin/actions/configuration/ |
| **Utilizing Docker within Actions** (DinD vs. socket mount) | https://forgejo.org/docs/latest/admin/actions/docker-access/ |
| **Securing Actions deployments** | https://forgejo.org/docs/latest/admin/actions/security/ |
| **Config cheat sheet** (all `app.ini` / `FORGEJO__*` env vars) | https://forgejo.org/docs/latest/admin/config-cheat-sheet/ |
| **Runner compose examples** (upstream repo, Anubis-protected) | https://code.forgejo.org/forgejo/runner/src/branch/main/examples/docker-compose |
| **Runner config example** (`config.example.yaml`) | https://code.forgejo.org/forgejo/runner/src/branch/main/internal/pkg/config/config.example.yaml |
| **Forgejo source / releases** | https://codeberg.org/forgejo/forgejo |
| **Runner source / releases** | https://codeberg.org/forgejo/runner |

Images: `codeberg.org/forgejo/forgejo:17` (mirror: `data.forgejo.org/forgejo/forgejo:17`)
and `data.forgejo.org/forgejo/runner:13`. The runner image runs as UID/GID
`1000:1000` (not root).

## Key excerpts

### Forgejo server compose (official)

```yaml
networks:
  forgejo:
    external: false

services:
  server:
    image: codeberg.org/forgejo/forgejo:17
    container_name: forgejo
    environment:
      - USER_UID=1000
      - USER_GID=1000
    restart: always
    networks:
      - forgejo
    volumes:
      - ./forgejo:/data
      - /etc/localtime:/etc/localtime:ro
    ports:
      - '3000:3000'
      - '222:22'
```

Config can be overridden with env vars named
`FORGEJO__<SECTION>__<KEY>` (case-insensitive section), e.g.
`FORGEJO__repository__ENABLE_PUSH_CREATE_USER=true`. The volume must be owned
by `USER_UID:USER_GID`.

### Runner compose with Docker-in-Docker (official)

```yaml
services:
  docker-in-docker:
    image: docker:dind
    privileged: 'true'
    command: ['dockerd', '-H', 'tcp://0.0.0.0:2375', '--tls=false']
    restart: 'unless-stopped'

  runner:
    image: 'data.forgejo.org/forgejo/runner:13'
    depends_on:
      docker-in-docker:
        condition: service_started
    environment:
      DOCKER_HOST: tcp://docker-in-docker:2375
    user: 1000:1000   # docs use 1001:1001 with matching ./data ownership
    volumes:
      - ./data:/data
    restart: 'unless-stopped'
    command: 'forgejo-runner daemon --config runner-config.yml'
```

Generate the default config with:

```sh
docker run --rm data.forgejo.org/forgejo/runner:13 \
  forgejo-runner generate-config > data/runner-config.yml
```

### Runner registration (v13+)

Runner 13's default config uses named `server.connections` rather than the
older top-level `server` fields:

```yaml
server:
  connections:
    forgejo:
      url: http://forgejo:3000/
      uuid: <runner-uuid>
      token: <40-char-hex-secret>
```

Two ways to obtain `uuid` + `token`:

1. **Interactive**: create a runner in the UI at `/admin/actions/runners`
   (or org/user/repo settings) and copy the displayed UUID and token.
2. **Offline registration** (good for automation): on the Forgejo host run

   ```sh
   forgejo forgejo-cli actions register --name runner-name --scope <scope> \
     --secret <40-hex-chars>
   ```

   It prints the runner UUID. Use that UUID and the same 40-char secret as
   `token` in the runner config. `--scope` selects system/org/user/repo.

### Labels

Labels map a workflow `runs-on` name to a container image:

```yaml
runner:
  labels:
    - docker:docker://data.forgejo.org/oci/node:lts
    - ubuntu-latest:docker://ghcr.io/catthehacker/ubuntu:act-latest
```

`docker` label type runs each job as root inside the given image. Common
actions such as `actions/checkout@v7` need Node.js, so use a Node-based image.
For Docker inside jobs, pair with DinD and set `container.docker_host`.
