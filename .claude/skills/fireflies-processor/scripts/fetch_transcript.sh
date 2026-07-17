#!/usr/bin/env bash
set -euo pipefail

# Extracts a Fireflies transcript ID from either a raw ID or a Fireflies
# app URL of the form https://app.fireflies.ai/view/<title>::<id>
extract_transcript_id() {
  local input="$1"
  if [[ "$input" =~ ^https?:// ]]; then
    echo "${input##*::}"
  else
    echo "$input"
  fi
}

main() {
  if [[ $# -lt 1 ]]; then
    echo "Usage: fetch_transcript.sh <transcript-id-or-url>" >&2
    exit 1
  fi

  if [[ -z "${FIREFLIES_API_KEY:-}" ]]; then
    echo "Error: FIREFLIES_API_KEY environment variable is not set" >&2
    exit 1
  fi

  local transcript_id
  transcript_id=$(extract_transcript_id "$1")

  local query='query Transcript($transcriptId: String!) { transcript(id: $transcriptId) { id title dateString privacy speakers { id name } sentences { index speaker_name speaker_id text start_time end_time } summary { keywords action_items outline overview gist meeting_type topics_discussed } analytics { sentiments { negative_pct neutral_pct positive_pct } categories { questions date_times metrics tasks } speakers { speaker_id name duration word_count } } meeting_attendees { displayName email phoneNumber location } duration } }'

  local escaped_query
  escaped_query=$(printf '%s' "$query" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))')

  local payload
  payload=$(printf '{"query": %s, "variables": {"transcriptId": "%s"}}' "$escaped_query" "$transcript_id")

  local response
  response=$(curl -sS -X POST "https://api.fireflies.ai/graphql" \
    -H "Authorization: Bearer $FIREFLIES_API_KEY" \
    -H "Content-Type: application/json" \
    -d "$payload")

  if echo "$response" | grep -q '"errors"'; then
    echo "Error: Fireflies API returned an error:" >&2
    echo "$response" >&2
    exit 1
  fi

  echo "$response"
}

# Allow sourcing (for tests) without executing main
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  main "$@"
fi
