# The progress comment of an issue (#87): one comment, edited at every change of a stage's state.
# Sourced by factory.sh after lib.sh; not executable alone. Its functions never stop the run.
# shellcheck shell=bash

# Not implemented yet: stubs, so that the tests of #87 run and fail on their assertions.
progress_render() { cat >/dev/null; }
progress_apply() { return 0; }
progress_run_url() { :; }
progress_start() { :; }
progress_refresh() { :; }
progress_running() { :; }
progress_stage_end() { :; }
progress_back() { :; }
progress_stop() { :; }
progress_finish() { :; }
progress_settle() { :; }
