# Glossary

- **Real check failure**: a failed CI check of the pull request whose log is readable and matches no account-limit pattern; the only check result that returns a change to implementation. Avoid: genuine failure, true failure.
- **Usage-limited check**: a failed CI check whose log matches an account-limit pattern (`core/limits.tsv`, `FACTORY_LIMIT_PATTERN`). Avoid: rate-limited check, quota failure.
- **Sandbox placeholder**: an untracked, not ignored, 0-byte regular file without owner write permission that the stage agents' sandbox leaves in the worktree for a protected path; never committed. Avoid: stub file, dummy file, sandbox artefact.
