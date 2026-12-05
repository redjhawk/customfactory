# Blocking review findings (round 1)

## R1-01 [spec] `core/bin/lib.sh:274`

Technical spec, 'Unremovable placeholders': 'Step 1 of the next call strips from that marker line to the end of the file, so the entries never outlive the stage that made them.' The exclude file (`.git/info/exclude`) belongs to the owner, and the issue's own workaround tells owners to add lines to it. The block has no end marker and the awk keeps only what comes before `# agent-factory placeholders`. So when an unremovable placeholder adds the block, and the owner then appends their own exclude lines (for example the workaround list from the issue), the next agent run silently deletes those lines. The factory should strip only its own entries, never the owner's data. Suggested fix: close the block with an end marker (for example `# end agent-factory placeholders`) and strip only from the start marker to the end marker. Then add a test case to placeholders.test.sh where a line appended after the block survives the next `drop_placeholders`.

Triage: Confirmed at core/bin/lib.sh:274: the awk keeps only the lines before '# agent-factory placeholders' and has no end marker. Any line the owner adds to .git/info/exclude after the block (the issue's own workaround tells owners to edit this file) is deleted without notice on the next drop_placeholders call. That is data loss in a file the owner controls. The code matches the technical spec's wording, but the spec's design destroys owner data, so it still blocks.

