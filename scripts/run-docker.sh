#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="/tmp/alpha-signal-reminder.env"

# Build clean env file (strip inline comments and quotes)
grep -v '^#' "$PROJECT_DIR/.env" \
  | sed 's/[[:space:]]*#.*//' \
  | grep -v '^$' \
  | sed 's/^\([^=]*\)="\(.*\)"$/\1=\2/' \
  | sed "s/^\([^=]*\)='\(.*\)'$/\1=\2/" \
  > "$ENV_FILE"

# Stop existing container if running
docker stop alpha-signal-reminder 2>/dev/null && echo "Stopped existing container" || true

docker run --rm -d \
  --name alpha-signal-reminder \
  --env-file "$ENV_FILE" \
  -e NODE_ENV=production \
  -v "$PROJECT_DIR/sources.json:/app/sources.json:ro" \
  -v "$PROJECT_DIR/callers.json:/app/callers.json:ro" \
  -p 3000:3000 \
  alpha-signal-reminder

echo "Container started. Logs:"
sleep 2
docker logs alpha-signal-reminder
