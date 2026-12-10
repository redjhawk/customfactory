# UC-FOLDERRULE-002: Preview the rewrite with `factory update --dry-run`

**Covers:** FR-FOLDERRULE-008

## Actor

Owner.

## Preconditions

- `.factory/config.sh` holds a folder command rule, for example `"Bash(bash tests/:*)"`.

## Main flow

1. The owner runs `factory update --dry-run`.
2. The factory reports what the update would do.
3. The factory lists each rewrite it would make as `<before> → <after>` (`Bash(bash tests/:*) → Bash(bash tests/*)`).
4. The factory writes nothing to `.factory/config.sh`.

## Alternative and error flows

- **3a. No folder command rule:** no rewrite is listed.

## Postconditions

- `.factory/config.sh` is unchanged.
- The owner knows which rules a real update would rewrite.
