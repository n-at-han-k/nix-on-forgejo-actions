# actions/attic-cache

Reusable Forgejo composite actions for adding Attic binary caching to any workflow.
Forgejo is configured with `DEFAULT_ACTIONS_URL=http://forgejo.localhost:3001`,
so `actions/...` resolves to this instance's `actions` organization.

```yaml
steps:
  - uses: https://data.forgejo.org/actions/checkout@v7

  - uses: actions/attic-cache/setup@main
    with:
      endpoint: http://attic:8080
      cache: ci
      token: ${{ secrets.ATTIC_TOKEN }}

  # ... build steps ...

  - if: always()
    uses: actions/attic-cache/push@main
    with:
      cache: ci
```

`setup` logs in, creates/configures the cache, and enables it in Nix.
`push` finds valid `/nix/store` paths from the job and uploads them with retries.
The token needs `pull`, `push`, `create-cache`, `configure-cache`, and
`configure-cache-retention` permissions for the cache.
