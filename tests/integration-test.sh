#!/usr/bin/env bash
# Integration tests for the API Gateway project.
# Requires: the stack running (docker compose up -d --wait), bash, curl, docker.
# Writes a Markdown report with expected vs actual results to tests/results/test-report.md.
# API keys are read from .env and are never printed; commands in the report show $SHOP_CLIENT_KEY.
set -uo pipefail

cd "$(dirname "$0")/.."
ROOT=$(pwd)
GW=${GW:-http://127.0.0.1:8000}
RESULTS="$ROOT/tests/results"
REPORT="$RESULTS/test-report.md"
mkdir -p "$RESULTS"

if [[ ! -f .env ]]; then echo "missing .env (run scripts/init-env.sh)"; exit 2; fi
set -a; . ./.env; set +a

PROJECT=api-gateway-project
PASS=0; FAIL=0
ROWS=()
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# --- helpers -------------------------------------------------------------------
# req METHOD URL [curl args...] -> sets CODE, BODY, HEADERS
req() {
  local method=$1 url=$2; shift 2
  CODE=$(curl -s -m 10 -X "$method" -D "$TMP/h" -o "$TMP/b" -w '%{http_code}' "$@" "$url")
  BODY=$(cat "$TMP/b" 2>/dev/null)
  HEADERS=$(tr -d '\r' < "$TMP/h" 2>/dev/null)
}
header() { grep -i "^$1:" <<<"$HEADERS" | head -1 | cut -d' ' -f2- ; }
mdesc() { sed -e 's/|/\\|/g' <<<"$1" | tr '\n' ' '; }

# record ID SCENARIO COMMAND EXPECTED ACTUAL OK(0/1)
record() {
  local status
  if [[ $6 == 0 ]]; then status="PASS"; PASS=$((PASS+1)); else status="FAIL"; FAIL=$((FAIL+1)); fi
  ROWS+=("| $1 | $(mdesc "$2") | \`$(mdesc "$3")\` | $(mdesc "$4") | $(mdesc "$5") | **$status** |")
  printf '%-4s %-5s %s\n      expected: %s\n      actual:   %s\n' "$1" "$status" "$2" "$4" "$5"
}
check() { "$@" >/dev/null 2>&1; echo $?; }

wait_healthy() {  # wait_healthy SERVICE
  for _ in $(seq 1 60); do
    s=$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q "$1")" 2>/dev/null)
    [[ $s == healthy ]] && return 0
    sleep 2
  done
  return 1
}

KEY_HDR=(-H "apikey: $SHOP_CLIENT_KEY")

echo "Gateway: $GW"
echo

# --- 1-2. health endpoints -------------------------------------------------------
req GET "$GW/health/orders"
record T01 "Health of order-service via gateway (no key needed)" \
  "curl $GW/health/orders" "200, body service=order-service, status=UP" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY") $(grep -o '"status":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 200 -a -n "$(grep '"service":"order-service"' <<<"$BODY")")"

req GET "$GW/health/inventory"
record T02 "Health of inventory-service via gateway (no key needed)" \
  "curl $GW/health/inventory" "200, body service=inventory-service, status=UP" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY") $(grep -o '"status":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 200 -a -n "$(grep '"service":"inventory-service"' <<<"$BODY")")"

# --- 3-6. routing ----------------------------------------------------------------
req GET "$GW/api/orders" "${KEY_HDR[@]}"
ORDERS_RID=$(header X-Request-ID)
record T03 "GET /api/orders with valid key is routed to order-service" \
  "curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/orders" \
  "200, body service=order-service, X-Request-ID header" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY"), X-Request-ID=$ORDERS_RID" \
  "$(check test "$CODE" = 200 -a -n "$(grep '"service":"order-service"' <<<"$BODY")" -a -n "$ORDERS_RID")"

req POST "$GW/api/orders" "${KEY_HDR[@]}" -H 'Content-Type: application/json' -d '{"sku":"SKU-1003","quantity":1}'
record T04 "POST /api/orders creates an order in order-service" \
  "curl -X POST -H 'apikey: \$SHOP_CLIENT_KEY' -d '{\"sku\":\"SKU-1003\",\"quantity\":1}' $GW/api/orders" \
  "201, body service=order-service, status CREATED" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY") $(grep -o '"status":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 201 -a -n "$(grep '"status":"CREATED"' <<<"$BODY")")"

req GET "$GW/api/inventory" "${KEY_HDR[@]}"
record T05 "GET /api/inventory with valid key is routed to inventory-service" \
  "curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/inventory" \
  "200, body service=inventory-service" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 200 -a -n "$(grep '"service":"inventory-service"' <<<"$BODY")")"

req PUT "$GW/api/inventory/SKU-1003" "${KEY_HDR[@]}" -H 'Content-Type: application/json' -d '{"quantity":12}'
record T06 "PUT /api/inventory/SKU-1003 updates stock (path after prefix is kept)" \
  "curl -X PUT -H 'apikey: \$SHOP_CLIENT_KEY' -d '{\"quantity\":12}' $GW/api/inventory/SKU-1003" \
  "200, service=inventory-service, quantity=12" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY") $(grep -o '"quantity":[0-9]*' <<<"$BODY")" \
  "$(check test "$CODE" = 200 -a -n "$(grep '"quantity":12' <<<"$BODY")")"

# --- 7-8. authentication ---------------------------------------------------------
req GET "$GW/api/orders"
record T07 "Missing API key is rejected by the gateway" \
  "curl $GW/api/orders" "401, 'No API key found in request', not forwarded" \
  "$CODE, $(grep -o '"message":"[^"]*"' <<<"$BODY"), via=$(header Via || true)" \
  "$(check test "$CODE" = 401)"

req GET "$GW/api/inventory" -H "apikey: invalid-key-123"
record T08 "Invalid API key is rejected by the gateway" \
  "curl -H 'apikey: invalid-key-123' $GW/api/inventory" "401, 'Unauthorized', not forwarded" \
  "$CODE, $(grep -o '"message":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 401)"

req GET "$GW/api/orders?apikey=$SHOP_CLIENT_KEY"
record T09 "Key in the query string is not accepted (key_in_query=false)" \
  "curl '$GW/api/orders?apikey=\$SHOP_CLIENT_KEY'" "401" "$CODE" \
  "$(check test "$CODE" = 401)"

# --- 10-11. unknown path / method -------------------------------------------------
req GET "$GW/api/unknown" "${KEY_HDR[@]}"
record T10 "Unknown path" \
  "curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/unknown" "404, 'no Route matched with those values'" \
  "$CODE, $(grep -o '"message":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 404)"

req DELETE "$GW/api/orders/1" "${KEY_HDR[@]}"
record T11 "Method not allowed on the route (DELETE /api/orders/1)" \
  "curl -X DELETE -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/orders/1" "404, no route for this method" \
  "$CODE, $(grep -o '"message":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 404)"

# --- 12. rate limit ----------------------------------------------------------------
codes=()
last_headers=""
for i in $(seq 1 13); do
  req GET "$GW/api/inventory" -H "apikey: $RATELIMIT_TESTER_KEY"
  codes+=("$CODE")
  [[ $CODE == 429 ]] && last_headers="RateLimit-Limit=$(header RateLimit-Limit) RateLimit-Remaining=$(header RateLimit-Remaining) Retry-After=$(header Retry-After)"
done
n200=$(printf '%s\n' "${codes[@]}" | grep -c '^200$')
n429=$(printf '%s\n' "${codes[@]}" | grep -c '^429$')
record T12 "Rate limit: 13 requests in a row as consumer ratelimit-tester (limit 10/min)" \
  "for i in \$(seq 13); do curl -H 'apikey: \$RATELIMIT_TESTER_KEY' $GW/api/inventory; done" \
  "at most 10 x 200, then 429 'API rate limit exceeded' with RateLimit/Retry-After headers" \
  "codes: ${codes[*]} -> ${n200}x200, ${n429}x429; $last_headers" \
  "$(check test "$n200" -le 10 -a "$n429" -ge 3 -a "${codes[12]}" = 429)"

req GET "$GW/api/orders" "${KEY_HDR[@]}"
record T13 "Rate limit is per consumer: shop-client is not affected" \
  "curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/orders" "200" "$CODE" \
  "$(check test "$CODE" = 200)"

# --- 14-16. network isolation ------------------------------------------------------
host_ok=0; host_out=""
for port in 8080 8081 8082; do
  out=$(curl -s -m 3 "http://127.0.0.1:$port/health" 2>&1); rc=$?
  if grep -q '"service":"\(order\|inventory\)-service"' <<<"$out"; then host_ok=1; fi
  host_out+="127.0.0.1:$port -> rc=$rc; "
done
published=$(docker compose port order-service 8081 2>&1; docker compose port inventory-service 8082 2>&1)
record T14 "Direct access from the host to backend ports fails" \
  "curl http://127.0.0.1:8081/health (also 8080, 8082); docker compose port order-service 8081" \
  "connection fails, no backend port published" \
  "$host_out published: $(tr '\n' ' ' <<<"$published")" \
  "$(check test $host_ok = 0)"

edge_out=$(docker run --rm --network ${PROJECT}_edge curlimages/curl:8.11.1 -s -m 5 http://order-service:8081/health 2>&1); edge_rc=$?
record T15 "Client container on the edge network cannot reach a backend directly" \
  "docker run --rm --network ${PROJECT}_edge curlimages/curl -m 5 http://order-service:8081/health" \
  "fails (backend is only on the internal backend network)" \
  "exit code $edge_rc $(head -c 120 <<<"$edge_out")" \
  "$(check test $edge_rc -ne 0)"

int_out=$(docker run --rm --network ${PROJECT}_backend curlimages/curl:8.11.1 -s -m 5 http://inventory-service:8082/health 2>&1); int_rc=$?
record T16 "Inside the internal backend network (where Kong is) the service is reachable" \
  "docker run --rm --network ${PROJECT}_backend curlimages/curl http://inventory-service:8082/health" \
  "200 body from inventory-service" \
  "exit code $int_rc $(head -c 120 <<<"$int_out")" \
  "$(check grep -q inventory-service <<<"$int_out")"

# --- 17-19. backend outage and recovery ---------------------------------------------
since=$(date -u +%Y-%m-%dT%H:%M:%SZ)
docker compose stop inventory-service >/dev/null 2>&1
req GET "$GW/api/inventory" "${KEY_HDR[@]}"
down_code=$CODE; down_body=$(grep -o '"message":"[^"]*"' <<<"$BODY")
sleep 1
reason=$(docker compose logs --since "$since" --no-log-prefix kong 2>&1 | grep -E '\[error\]' | grep -oE '(connect\(\) failed[^,]*|upstream timed out[^,]*|name resolution failed|could not be resolved[^,]*|failed the initial dns/balancer resolve[^,]*)' | head -1)
record T17 "inventory-service stopped: gateway returns a controlled error" \
  "docker compose stop inventory-service; curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/inventory" \
  "502/503/504 from Kong (JSON message), reason in Kong error log" \
  "$down_code, $down_body; log: ${reason:-<not found>}" \
  "$(check test \( "$down_code" = 502 -o "$down_code" = 503 -o "$down_code" = 504 \) -a -n "$reason")"

req GET "$GW/api/orders" "${KEY_HDR[@]}"
record T18 "order-service keeps working while inventory-service is down" \
  "curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/orders" "200 from order-service" "$CODE" \
  "$(check test "$CODE" = 200)"

docker compose start inventory-service >/dev/null 2>&1
wait_healthy inventory-service
req GET "$GW/api/inventory" "${KEY_HDR[@]}"
record T19 "After restart the inventory route works again" \
  "docker compose start inventory-service; curl -H 'apikey: \$SHOP_CLIENT_KEY' $GW/api/inventory" \
  "200, service=inventory-service" \
  "$CODE, $(grep -o '"service":"[^"]*"' <<<"$BODY")" \
  "$(check test "$CODE" = 200)"

# --- 20-22. observability ---------------------------------------------------------
sleep 1
docker compose logs --no-log-prefix kong > "$RESULTS/kong.log" 2>&1
docker compose logs --no-log-prefix order-service > "$RESULTS/order-service.log" 2>&1
docker compose logs --no-log-prefix inventory-service > "$RESULTS/inventory-service.log" 2>&1

gw_line=$(grep -F "\"correlation_id\":\"$ORDERS_RID\"" "$RESULTS/kong.log" | head -1)
gw_summary="route=$(grep -o '"route_name":"[^"]*"' <<<"$gw_line" | cut -d'"' -f4) service=$(grep -o '"service_name":"[^"]*"' <<<"$gw_line" | cut -d'"' -f4) status=$(grep -o '"status":[0-9]*' <<<"$gw_line" | head -1 | cut -d: -f2) latency_ms=$(grep -o '"request":[0-9]\+' <<<"$gw_line" | cut -d: -f2) started_at=$(grep -o '"started_at":[0-9]*' <<<"$gw_line" | cut -d: -f2)"
record T20 "Gateway log line has time, route, service, status, latency and request ID" \
  "docker compose logs kong | grep '$ORDERS_RID'" \
  "JSON line with started_at, route_name, service_name, status, latencies, correlation_id" \
  "$gw_summary" \
  "$(check test -n "$gw_line" -a -n "$(grep '"route_name":"orders-api"' <<<"$gw_line")")"

be_line=$(grep -F "requestId=$ORDERS_RID" "$RESULTS/order-service.log" | head -1 | sed 's/.*access *: //')
record T21 "Same request ID appears in the order-service log (gateway -> backend correlation)" \
  "docker compose logs order-service | grep '$ORDERS_RID'" \
  "backend access line with the same X-Request-ID" \
  "${be_line:-<not found>}" \
  "$(check test -n "$be_line")"

leaks=$(cat "$RESULTS"/*.log | grep -c -F -e "$SHOP_CLIENT_KEY" -e "$RATELIMIT_TESTER_KEY")
record T22 "No API key appears in any gateway or backend log" \
  "docker compose logs | grep -c <each key>" "0 occurrences" "$leaks occurrences" \
  "$(check test "$leaks" = 0)"

# --- final state ---------------------------------------------------------------------
state=$(docker compose ps --format '{{.Service}}={{.Health}}' | tr '\n' ' ')

{
  echo "# Integration test report"
  echo
  echo "- Date: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  echo "- Gateway: $GW (Kong $(docker compose exec -T kong kong version 2>/dev/null | tr -d '\r'))"
  echo "- Result: **$PASS passed, $FAIL failed**"
  echo "- Services after the run: $state"
  echo
  echo "| # | Scenario | Command | Expected | Actual | Result |"
  echo "|---|---|---|---|---|---|"
  printf '%s\n' "${ROWS[@]}"
  echo
  echo "Raw logs of this run: tests/results/kong.log, order-service.log, inventory-service.log (git-ignored)."
} > "$REPORT"

echo
echo "$PASS passed, $FAIL failed. Report: tests/results/test-report.md"
echo "Services: $state"
[[ $FAIL == 0 ]]
