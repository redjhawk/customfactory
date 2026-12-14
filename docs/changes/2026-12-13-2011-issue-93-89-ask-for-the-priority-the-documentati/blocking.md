# Blocking review findings (round 1)

## R1-02 [spec] `evals/scenarios/skill-request-writes-issues/scenario.sh:17`

TC-009 (FR-REQPREP-005/006: the Documentation section lists "the user documentation the change updates and what each must say, or none with the reason; and the changelog entry") expects that "both name the changelog entry" and that a use case with no documentation impact says `none` with a reason. documented() only checks that a **Documentation** heading exists before **Depends on**; an empty section, or one without a changelog line, passes. Suggested fix: in documented(), extract the lines between **Documentation** and the next ** heading and require a non-empty bullet list that mentions the changelog (e.g. grep -qi changelog), and either a document path or `none` followed by a reason.

Triage: Verified: `documented()` in evals/scenarios/skill-request-writes-issues/scenario.sh:18-25 only checks that a `**Documentation**` heading comes before `**Depends on**`. An empty section, or one with no changelog entry and no document or `none` with a reason, passes. So the evaluation that technical.md:106 names for TC-009 does not prove what TC-009 expects (FR-REQPREP-005). The developer wrote scenario.sh, and it is not a locked test file.

