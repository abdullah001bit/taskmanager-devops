#!/usr/bin/env bash
# Runs a scan, prints its output, and adds it to the summary page of the workflow run.
set -uo pipefail

title="${1:?usage: ci-report.sh <title> <command>...}"
shift
output=$("$@" 2>&1)
status=$?
printf '%s\n' "$output"
{
  printf '### %s: %s\n\n```\n' "$title" "$([[ $status == 0 ]] && echo passed || echo failed)"
  # Only the results: no colours, logo or progress messages.
  printf '%s\n' "$output" | sed -E 's/\x1b\[[0-9;]*m//g' |
    LC_ALL=C.UTF-8 grep -E '^[0-9:]+(AM|PM) (INF|WRN)|^(│|┌|├|└)|^(Total|Tests|Failures|Finding|RuleID|File):' || true
  printf '```\n'
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit "$status"
