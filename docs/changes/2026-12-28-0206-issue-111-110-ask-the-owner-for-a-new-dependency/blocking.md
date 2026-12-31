# Blocking review findings (round 8)

## R8-01 [spec] `docs/specifications/dependency-question/technical.md:22`

Triage R7-02 asked to remove the round-6 sentence and restore item 1 as it was at ce1fd28. The sentence is gone, but the revert also removed the line break between items 1 and 2. Line 22 now reads "... checks it names no `package.json`).2. **Question.** For each new package ...". Item 2 (Question, FR-DEPQ-001 to 003) is no longer a list item of its own: it is glued to the end of the Definition paragraph, and the numbered list goes 1, 3, 4. A reader or agent looking for the question's content under item 2 will miss it. Fix: put `2. **Question.** ...` back on its own line right after the `package.json`).` sentence, as at ce1fd28.

Triage: Confirmed: docs/specifications/dependency-question/technical.md line 22 contains "`package.json`).2. **Question.**", so item 2 (FR-DEPQ-001 to 003) is merged into item 1 and the numbered list reads 1, 3, 4. This is a regression from the R7-02 revert, and it hides the question's specification from readers and agents.

