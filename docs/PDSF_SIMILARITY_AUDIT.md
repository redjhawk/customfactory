# PDSF/CustomFactory source-similarity audit

Date: 2026-11-29

## Scope and provenance basis

- PDSF snapshot: commit `9c1938568332cdcf2213f8834864528d6351b0b4`.
- CustomFactory snapshot: current audited working tree, derived from commit `4645302def9cf26654dad42c4de7a5930723cb64`.
- Matt Pocock snapshot: commit `6f7f783`; its copied/adapted files are excluded under `THIRD_PARTY_NOTICES.md`.

**PDSF contributed ideas and workflow concepts, not source code or protected wording.** CustomFactory states that it independently reimplemented those concepts in its own architecture, prompts, scripts and validation model.

This is a static technical comparison. It is not a determination of originality or infringement and does not replace a manual or legal review.

## Reproducible method

Run:

```sh
python3 tools/audit_pdsf_similarity.py \
  --pdsf /tmp/pdsf-audit \
  --customfactory /home/redjhawk/src/customfactory \
  --json-out /tmp/pdsf-audit-report.json
```

The script inventories PDSF and CustomFactory by file type and excludes:

- `.git/` and `node_modules/`;
- generated `evals/results/` and `evals/fixture/` trees; and
- files individually listed in `THIRD_PARTY_NOTICES.md` as copied or adapted from Matt Pocock.

It separates source-bearing files into:

- code: `.sh`, `.bash`, `.mjs`, `.js`, `.ts`, `.tsx`, `.jsx`, `.py`, `.c`, `.h`, `.rs`, `.go`, `.java`, `.kt`, `.json`, `.toml`, `.yaml` and `.yml`; and
- text: `.md`, `.txt`, `.prompt`, `.adoc` and `.rst`.

Normalization for code:

1. Remove comment lines beginning with `#` or `//`.
2. Replace string literals with `<str>`.
3. Replace numbers with `<num>`.
4. Collapse whitespace.

Normalization for text:

1. Replace URLs with `<url>`.
2. Lowercase text and reduce punctuation to whitespace.
3. Preserve each line for block comparison.
4. Collapse whitespace per line.

Direct matches are detected as:

- exact normalized whole files;
- exact normalized blocks of 5 consecutive code lines; and
- exact normalized blocks of 10 consecutive text lines.

Shingle metrics are supplementary diagnostics:

- code uses 5-token sequences; and
- text uses 10-word sequences.

## Current direct-match figures

| Measurement | Result |
|---|---:|
| PDSF code files compared | 43 |
| CustomFactory code files compared | 58 |
| PDSF text files compared | 70 |
| CustomFactory text files compared | 32 |
| Exact normalized whole code files | 0 |
| Exact normalized whole text files | 0 |
| Exact normalized 5-line code blocks | 0 |
| Exact normalized 10-line text blocks | 0 |
| Exact normalized 10-line code blocks | 0 |

## Supplementary overlap figures

| Diagnostic | Result |
|---|---:|
| Code 5-token Jaccard | 4.240% |
| Code 5-token Dice | 8.135% |
| Text 10-word Jaccard | 0.000% |
| Text 10-word Dice | 0.000% |

These shingle figures are not percentages of copied PDSF material. Jaccard and Dice measure overlap between sets of short sequences and are sensitive to repeated imports, shell syntax, test boilerplate and common prose terms. They are reported only to quantify residual low-level overlap.

### Why the code Dice value is 8.135%

The code Dice coefficient is a set-overlap statistic over normalized sequences of five tokens. In the audited pass:

- PDSF produced 28,473 unique 5-token sequences.
- CustomFactory produced 35,130 unique 5-token sequences.
- The two sets shared 2,587 sequences.

The value is calculated as:

$$
\text{Dice} = \frac{2 \times 2587}{28473 + 35130} \times 100 = 8.135\%
$$

This means 8.135% of the two shingle totals overlap by the Dice formula. It is not the percentage of CustomFactory code copied from PDSF.

The overlap is partly attributable to unavoidable, low-level patterns such as imports, Bash conditionals and loops, Node.js test imports, `assert` calls, temporary directories, cleanup calls and repeated command structures. Jaccard and Dice compare unique sequences, so repeated boilerplate, comments and language syntax can inflate or reduce the result independently of protectable code reuse.

The stronger direct-match findings remain:

- 0 exact normalized whole code files;
- 0 exact normalized blocks of 5 consecutive code lines; and
- 0 exact normalized blocks of 10 consecutive code lines.

The remaining shingle overlap does not establish copying, and exact-match evidence should not be used alone as a complete legal conclusion.

## Direct matches found

No exact normalized whole file or exact normalized consecutive block was found in the automated comparison.

The broad exact-line search found only common implementation statements, such as:

- `import assert from 'node:assert/strict';`
- `import { tmpdir } from 'node:os';`
- `rmSync(...)`

These are framework, language and test boilerplate, not PDSF-specific implementation blocks.

## Independently reimplemented concepts

PDSF concepts consulted and reimplemented by CustomFactory include:

- agent-driven execution of a live user journey;
- recording a decision only when it prevents a concrete future mistake;
- assigning one authoritative writer for selected design records;
- repository health diagnostics;
- issue organization for autonomous implementation.

CustomFactory's implementation uses independently written names, prompts, scripts, validation gates and execution controls. PDSF source text and code are not represented in the third-party MIT scope.

The following expressions were rephrased after the initial review:

- ADRs now use `Design consequence:`, `Decision:`, `Reason:` and `Evidence:`.
- Live verification is described as execution of a user journey.
- Issue requests use outcome, situation, visible behavior, decision rules and acceptance examples.
- Existing ADR openings describe the harmful future change directly.

## Interpretation

The direct-match result is 0 exact whole files and 0 exact normalized 5-line code or 10-line text blocks. The text 10-word shingle overlap is 0.000%, while code shingle overlap is low and consistent with common language and test boilerplate.

A low overlap value cannot prove absence of copying, and an exact match alone would not determine infringement. This report therefore makes no categorical legal claim.

## Still required

- Manual review of PDSF and CustomFactory prompts, skills and explanatory documentation.
- Manual review of PDSF tutorial examples and CustomFactory evaluations.
- Full Git-history and commit-diff comparison.
- Review of the earlier software factory and contract ownership.
- Legal review before a material commercial release or formal claim.