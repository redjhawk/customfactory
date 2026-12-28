# Follow-ups of #112

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 In requirement_entries (core/bin/gates.sh:184-194), capture the ID with a group in REQUIRE

In requirement_entries (core/bin/gates.sh:184-194), capture the ID with a group in REQUIREMENT_DEFINITION or copy it to a local right after the first match, instead of re-matching BASH_REMATCH[0] against id_re.

## R1-03 Have requirement_entries take the file path as an argument and print it as a third column

Have requirement_entries take the file path as an argument and print it as a third column (printf '%s\t%s\t%s\n'), removing the sed with the invisible tab at core/bin/gates.sh:216-218.

## R1-04 Optionally iterate over the git diff output with `while IFS= read -r f` in restore_specifi

Optionally iterate over the git diff output with `while IFS= read -r f` in restore_specifications (core/bin/factory.sh:463) and start_specifications (core/bin/gates.sh:202).
