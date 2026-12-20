#!/usr/bin/env bash
# The interview of a skill, played turn by turn and checked (#154). Sourced by a scenario, or run directly:
#   bash evals/interview.sh check <transcript>
#   bash evals/interview.sh play <workdir> <first message>
# See evals/README.md. Not implemented yet.
# shellcheck shell=bash

interview_check() { echo "interview_check: not implemented" >&2; return 2; }
interview_play() { echo "interview_play: not implemented" >&2; return 2; }

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  case ${1:-} in
    check) shift; interview_check "$@" ;;
    play) shift; interview_play "$@" ;;
    *) echo "usage: $0 check <transcript> | play <workdir> <first message>" >&2; exit 2 ;;
  esac
fi
