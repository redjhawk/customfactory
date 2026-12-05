# Follow-ups of #64

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 core/bin/lib.sh:277: add a short comment saying the placeholder test uses `find -perm` rat

core/bin/lib.sh:277: add a short comment saying the placeholder test uses `find -perm` rather than `[ -w ]` because `-w` is always true for root, and that `-P` with `-type f` excludes symlinks.

## R2-01 core/bin/lib.sh:291-296: make `strip_placeholder_block` robust to a block without its end

core/bin/lib.sh:291-296: make `strip_placeholder_block` robust to a block without its end marker. Either strip only when both markers are present (`grep -qxF` for both), or buffer the skipped lines in awk and print them back at END when no end marker was seen. Add a case to tests/placeholders.test.sh where the end marker was deleted and the owner lines after the start marker survive.
