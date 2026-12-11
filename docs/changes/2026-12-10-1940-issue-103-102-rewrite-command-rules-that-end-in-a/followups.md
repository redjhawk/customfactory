# Follow-ups of #103

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 The folder-rule pattern `Bash(<prefix>/:*)` is defined twice: `core/bin/doctor.sh:27` (`^B

The folder-rule pattern `Bash(<prefix>/:*)` is defined twice: `core/bin/doctor.sh:27` (`^Bash\(([^()]+/):\*\)$`) and `install.sh:198` (`Bash\(([^()]+/):\*\)` in `fix_folder_rules`). Add a comment at each one that points to the other, so a future change updates both.

## R1-02 In `tests/install.test.sh`, the R6 scenario (lines 182-190) splits the R5 flow: the tamper

In `tests/install.test.sh`, the R6 scenario (lines 182-190) splits the R5 flow: the tamper and checksum steps at lines 191-193 belong to R5. Move the R6 block so it either comes after the checksum check at line 193 or goes before the R5 scenario. If it moves after the tamper step, R6 needs a release that has not been tampered with.
