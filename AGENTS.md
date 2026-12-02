# YTNext engineering instructions

Start with [development status](DEVELOPMENT_STATUS.md), [the backlog](docs/BACKLOG.md) and the closest test in [TEST_PLAN.md](TEST_PLAN.md). Read related Objective-C/C++ code and the baseline audit before changing behavior. Keep fixes small and preserve working, authorized behavior. Keep the upstream copyright, third-party attribution and existing preferences or provide an explicit migration.

Use owned fixtures, public Apple APIs when available, and a scoped review for private host interfaces. Do not add access, DRM, authentication, entitlement or paid-feature bypasses. Never download or distribute a proprietary host binary from this project. No credentials, user logs or account traces may enter Git or public workflows. Use local-first storage and explicit consent for third-party transmission. Test source and devices separately and record what was actually verified.

Commit focused changes on development branches. Public releases and consequential production changes require explicit owner approval. Never force-push. Consult [CONTRIBUTING.md](CONTRIBUTING.md) and [RELEASE_PROCESS.md](RELEASE_PROCESS.md).
