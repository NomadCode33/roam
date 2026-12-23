#!/usr/bin/env bash
set -euo pipefail
eval "$(npx supabase status -o env)"
export NEXT_PUBLIC_SUPABASE_URL="$API_URL"
export NEXT_PUBLIC_SUPABASE_ANON_KEY="$ANON_KEY"
export SUPABASE_SERVICE_ROLE_KEY="$SERVICE_ROLE_KEY"
export UPSTASH_REDIS_REST_URL=http://127.0.0.1:8079
export UPSTASH_REDIS_REST_TOKEN=local-test-token
export NEXT_PUBLIC_TURNSTILE_SITE_KEY=1x00000000000000000000AA
export NEXT_PUBLIC_SENTRY_DISABLED=1
export SENTRY_AUTH_TOKEN=
case "$NEXT_PUBLIC_SUPABASE_URL" in http://127.0.0.1*) ;; *) echo "not local"; exit 1 ;; esac
npx playwright test "$@"