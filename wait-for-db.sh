# Sourced by the Dockerfile CMD before the server starts.
#
# Railway starts Authorizer and its database at the same time. Authorizer exits
# if it cannot connect, which uses up restartPolicyMaxRetries within seconds and
# leaves the deploy failed. Wait for the database port first, for up to
# DB_WAIT_TIMEOUT seconds (default 60, 0 to skip), then start either way so that
# a wrong URL still fails with Authorizer's own error.
#
# Only postgres:// and postgresql:// URLs with a single host are handled; any
# other DATABASE_URL starts immediately, as before.

wait_for_db() {
  case "$DATABASE_URL" in
    postgres://* | postgresql://*) ;;
    *) return 0 ;;
  esac

  db_addr="${DATABASE_URL#*://}"
  db_addr="${db_addr%%\?*}"
  db_addr="${db_addr##*@}"
  db_addr="${db_addr%%/*}"
  case "$db_addr" in
    "" | *,* | \[*) return 0 ;;
  esac
  db_host="${db_addr%%:*}"
  db_port=5432
  case "$db_addr" in *:*) db_port="${db_addr##*:}" ;; esac

  db_deadline=$(($(date +%s) + ${DB_WAIT_TIMEOUT:-60}))
  until nc -w 2 "$db_host" "$db_port" </dev/null >/dev/null 2>&1; do
    if [ "$(date +%s)" -ge "$db_deadline" ]; then
      echo "Database at $db_host:$db_port is not reachable yet; starting Authorizer anyway" >&2
      return 0
    fi
    echo "Waiting for the database at $db_host:$db_port" >&2
    sleep 2
  done
}

wait_for_db
