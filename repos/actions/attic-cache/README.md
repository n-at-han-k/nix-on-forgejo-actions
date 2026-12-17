# actions/attic-cache

Single wrapper action for adding Attic binary caching to any Forgejo Actions job.
Forgejo uses `DEFAULT_ACTIONS_URL=http://forgejo:3001`, so `actions/...` resolves
to this instance's `actions` organization.

```yaml
steps:
  - uses: https://data.forgejo.org/actions/checkout@v7
  - uses: actions/attic-cache@main
    with:
      endpoint: http://attic:8080
      cache: ci
      token: ${{ secrets.ATTIC_TOKEN }}
      # push: "false"  # disable post-hook upload when using nix-fast-build --attic-cache
  # ... build steps ...
```

The `pre` hook logs in, creates/configures the cache, enables it in Nix, and
snapshots the initial `/nix/store` contents. The `post` hook finds valid store
paths created after the snapshot and pushes them to Attic with retries. It runs
even if a build step fails.
