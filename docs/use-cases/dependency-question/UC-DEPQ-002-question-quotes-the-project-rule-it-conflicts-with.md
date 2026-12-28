# UC-DEPQ-002: The question quotes the project rule the package conflicts with

**Covers:** FR-DEPQ-003

## Actor

Owner; technical specifier.

## Preconditions

- The plan needs a new package (UC-DEPQ-001).
- Adding it goes against a rule: a line of `AGENTS.md` (for example "no runtime dependencies") or a decision record in `adr/`.

## Main flow

1. The technical specifier finds that the package conflicts with the rule.
2. It writes the dependency question with the usual content.
3. It quotes the rule and names the file it comes from (`AGENTS.md`, or the decision record's file).
4. The run stops for the owner.
5. The owner sees the rule next to the proposal and decides knowing the conflict.

## Alternative and error flows

- **1a. No rule conflicts:** the question carries no quoted rule.
- **3a. Several rules conflict:** each is quoted with its file.

## Postconditions

- The owner has the conflicting rule in front of them when they answer.

## Documentation changed

None beyond UC-DEPQ-009.
