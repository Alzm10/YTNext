# Release process

## 2.0 development branch

Work from the latest validated `feature/ytnext-2.0` revision. Record its source SHA, the RC1 pin, the host identity, native and owned-fixture evidence, and reviewed 8.1.4 archive hashes. Prefer the isolated [qualification build](BUILD.md) for source verification. The [2.0 acceptance checklist](docs/YTNEXT_2_0_VALIDATION.md) defines the device upgrade and rollback gates. Source workflow artifacts exclude host binaries and signing data.

Only the owner can approve public publication or consequential production changes. Start a release candidate from a passing `develop` revision and record the commit, upstream base, dependency versions and build identity.

- Resolve authorization and licensing for modules, artwork and binary dependencies.
- Verify source compilation, unit and applicable integration tests. Record each compatibility claim against a physical-device run.
- Validate backup, upgrade, migration and rollback with owned fixtures.
- Generate a changelog, SBOM, SHA-256 manifest and build provenance. Establish manifest signing under an approved owner key before publishing a signed manifest.
- Keep proprietary host binaries and signing credentials out of public workflows or repositories.
- Publish only after explicit owner approval and verify public files against the approved manifest.

A failing or unavailable required check keeps the candidate in development. Stable and beta channels remain unconfigured until a candidate completes development and owner review.

Generate the source SBOM with `python3 Tools/supply_chain.py sbom`, artifact manifests with `python3 Tools/supply_chain.py checksums PATH...`, and draft changelog entries with `bash Tools/changelog_since.sh BASE_REVISION`. Review open advisory candidates and licenses. The manifest generation commands do not sign, upload, or publish anything.

For the first private device beta, use the [authorized local build, SideStore installation and rollback guide](docs/LOCAL_BETA.md). Record each gate against the exact beta commit and host before packaging.
