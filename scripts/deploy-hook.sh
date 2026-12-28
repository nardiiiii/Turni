#!/bin/zsh
# Stop hook di Claude Code: reinstalla l'app se i sorgenti sono cambiati.
cd "$(dirname "$0")/.."
out=$(scripts/deploy.sh --if-changed 2>&1)
[[ -z "$out" ]] && exit 0
jq -n --arg m "$out" '{systemMessage: $m}'
