# Owner checklist: Crystal shards and Shardbox

Crystal has no registry to publish to: `shards install` takes a shard straight from its Git repository, and a version
is a tag `v<version>`. The release workflow (`.github/workflows/release.yml`) turns every tag into a GitHub release
with the source archive. Nothing needs an account, a key or a repository secret.

**State (2026-12-16):** 0.0.1 is tagged and released; projects install it with

```yaml
dependencies:
  exponentialcms_client:
    github: se7enxweb/exponentialcms-client-crystal
    version: ~> 0.0.1
```

## Optional: Shardbox

[Shardbox](https://shardbox.org) is the searchable index of shards. It lists a shard once it is in its catalog
([github.com/shardbox/catalog](https://github.com/shardbox/catalog)), and then follows the tags of the repository by
itself. Adding it is one pull request to the catalog, opened from the owner's account:

1. Fork <https://github.com/shardbox/catalog> and open the category file in `catalog/` that lists API clients
   (read the catalog's README for the current categories; the description of each file says what it holds).
2. Add the entry, in the alphabetical order of that file:

   ```yaml
   - github: se7enxweb/exponentialcms-client-crystal
     description: Client of the Exponential CMS content REST API, generated from its OpenAPI 3.1 contract
   ```

3. Open the pull request with the title `Add se7enxweb/exponentialcms-client-crystal`. After it is merged, the shard
   appears at <https://shardbox.org/shards/exponentialcms_client> within a day.

## Afterwards

- A new version is the next tag on `main` (`v0.0.2` ...), after `version` in `shard.yml`, `VERSION` in
  `src/exponentialcms_client.cr` and `CHANGELOG.md` are raised in one commit. A tag is never moved or deleted.
- The Contract workflow opens a pull request when the kernel's contract changes; merge it on green CI.
