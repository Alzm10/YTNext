# Upstream synchronization

Upstream is [itzzace/ytkace](https://github.com/itzzace/ytkace). The original YTNext base is the upstream `v1.2.0` tag at `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4`. Update the local upstream remote and compare the exact incoming tag or commit against the last accepted merge base. Inspect release notes and all changed paths. Do not download release binaries.

Start review in `upstream-sync`. Keep a report of authorization or privacy impacts, licenses, vendored dependency versions, selectors, preferences, build inputs and user data migrations. Re-run relevant checks and reproduce the reported behavior before copying fixes. Prefer selective changes and preserve attribution. Move reviewed changes through `develop` without automatic promotion or force pushes.
