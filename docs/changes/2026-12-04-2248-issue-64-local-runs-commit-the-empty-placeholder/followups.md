# Follow-ups of #64

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 core/bin/lib.sh:277: add a short comment saying the placeholder test uses `find -perm` rat

core/bin/lib.sh:277: add a short comment saying the placeholder test uses `find -perm` rather than `[ -w ]` because `-w` is always true for root, and that `-P` with `-type f` excludes symlinks.
