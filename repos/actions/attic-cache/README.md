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
  # ... build steps ...
```

The `pre` hook logs in, creates/configures the cache, and enables it in Nix.
The `post` hook finds valid `/nix/store` paths from the job and pushes them to
Attic with retries. It runs even if a build step fails.
