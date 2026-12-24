# Follow-ups of #149

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** when the latest release's tag is not `vX.Y.Z`, `core/bin/update.sh:58` fails th

**Problem:** when the latest release's tag is not `vX.Y.Z`, `core/bin/update.sh:58` fails through `check_ref` with 'invalid ref ... or no --ref for the latest release'. A user who passed no `--ref` is then pointed at their own input. No test covers a malformed latest tag.

**Suggested work:** for the resolved value, fail with a message that names where the tag came from (for example "the latest release of $REPO has the tag '$REF', not a release tag vX.Y.Z"). Add a case with a malformed `FAKE_LATEST` in `tests/update-ref.test.sh` that checks for a non-zero exit and no download.

## R1-02 Pad `update [--check] [--ref vX.Y.Z]` in the usage header of `core/bin/factory:11` so that

Pad `update [--check] [--ref vX.Y.Z]` in the usage header of `core/bin/factory:11` so that 'update to a newer release' lines up with the other descriptions.

## R1-03 In `core/bin/update.sh:56-58`, keep the early check at line 37 and validate only the tag t

In `core/bin/update.sh:56-58`, keep the early check at line 37 and validate only the tag that `latest_tag` returns, so an explicit `--ref` is not checked twice. This fits with the dedicated message suggested in R1-01.

## R1-04 Re-wrap the header paragraph of `core/bin/update.sh:7-11` to the width the file uses (abou

Re-wrap the header paragraph of `core/bin/update.sh:7-11` to the width the file uses (about 118 characters).

## R1-05 `tests/update-ref.test.sh:28-` embeds `wf.mjs` (a YAML reader and GitHub-expression evalua

`tests/update-ref.test.sh:28-` embeds `wf.mjs` (a YAML reader and GitHub-expression evaluator, about 300 lines) in a heredoc. Consider moving it to its own helper file under `tests/` with its own checks, or trimming it to the operators the workflows actually use.
