# Integration test report

- Date: 2026-12-13 12:13:25 UTC
- Gateway: http://127.0.0.1:8000 (Kong 3.9.1)
- Result: **21 passed, 1 failed**
- Services after the run: inventory-service=healthy kong=healthy order-service=healthy 

| # | Scenario | Command | Expected | Actual | Result |
|---|---|---|---|---|---|
| T01 | Health of order-service via gateway (no key needed)  | `curl http://127.0.0.1:8000/health/orders ` | 200, body service=order-service, status=UP  | 200, "service":"order-service" "status":"UP"  | **PASS** |
| T02 | Health of inventory-service via gateway (no key needed)  | `curl http://127.0.0.1:8000/health/inventory ` | 200, body service=inventory-service, status=UP  | 200, "service":"inventory-service" "status":"UP"  | **PASS** |
| T03 | GET /api/orders with valid key is routed to order-service  | `curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/orders ` | 200, body service=order-service, X-Request-ID header  | 200, "service":"order-service", X-Request-ID=f6b06081-1592-42e2-9d2e-a1567a473eca#3  | **PASS** |
| T04 | POST /api/orders creates an order in order-service  | `curl -X POST -H 'apikey: $SHOP_CLIENT_KEY' -d '{"sku":"SKU-1003","quantity":1}' http://127.0.0.1:8000/api/orders ` | 201, body service=order-service, status CREATED  | 201, "service":"order-service" "status":"CREATED"  | **PASS** |
| T05 | GET /api/inventory with valid key is routed to inventory-service  | `curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/inventory ` | 200, body service=inventory-service  | 200, "service":"inventory-service"  | **PASS** |
| T06 | PUT /api/inventory/SKU-1003 updates stock (path after prefix is kept)  | `curl -X PUT -H 'apikey: $SHOP_CLIENT_KEY' -d '{"quantity":12}' http://127.0.0.1:8000/api/inventory/SKU-1003 ` | 200, service=inventory-service, quantity=12  | 200, "service":"inventory-service" "quantity":12  | **PASS** |
| T07 | Missing API key is rejected by the gateway  | `curl http://127.0.0.1:8000/api/orders ` | 401, 'No API key found in request', not forwarded  | 401, "message":"No API key found in request", via=  | **PASS** |
| T08 | Invalid API key is rejected by the gateway  | `curl -H 'apikey: invalid-key-123' http://127.0.0.1:8000/api/inventory ` | 401, 'Unauthorized', not forwarded  | 401, "message":"Unauthorized"  | **PASS** |
| T09 | Key in the query string is not accepted (key_in_query=false)  | `curl 'http://127.0.0.1:8000/api/orders?apikey=$SHOP_CLIENT_KEY' ` | 401  | 401  | **PASS** |
| T10 | Unknown path  | `curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/unknown ` | 404, 'no Route matched with those values'  | 404, "message":"no Route matched with those values"  | **PASS** |
| T11 | Method not allowed on the route (DELETE /api/orders/1)  | `curl -X DELETE -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/orders/1 ` | 404, no route for this method  | 404, "message":"no Route matched with those values"  | **PASS** |
| T12 | Rate limit: 13 requests in a row as consumer ratelimit-tester (limit 10/min)  | `for i in $(seq 13); do curl -H 'apikey: $RATELIMIT_TESTER_KEY' http://127.0.0.1:8000/api/inventory; done ` | at most 10 x 200, then 429 'API rate limit exceeded' with RateLimit/Retry-After headers  | codes: 200 200 200 200 200 200 200 200 200 200 429 429 429 -> 10x200, 3x429; RateLimit-Limit=10 RateLimit-Remaining=0 Retry-After=2  | **PASS** |
| T13 | Rate limit is per consumer: shop-client is not affected  | `curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/orders ` | 200  | 200  | **PASS** |
| T14 | Direct access from the host to backend ports fails  | `curl http://127.0.0.1:8081/health (also 8080, 8082); docker compose port order-service 8081 ` | connection fails, no backend port published  | 127.0.0.1:8080 -> rc=7; 127.0.0.1:8081 -> rc=0; 127.0.0.1:8082 -> rc=0;  published: no port 8081/tcp for container api-gateway-project-order-service-1:  no port 8082/tcp for container api-gateway-project-inventory-service-1:    | **FAIL** |
| T15 | Client container on the edge network cannot reach a backend directly  | `docker run --rm --network api-gateway-project_edge curlimages/curl -m 5 http://order-service:8081/health ` | fails (backend is only on the internal backend network)  | exit code 28   | **PASS** |
| T16 | Inside the internal backend network (where Kong is) the service is reachable  | `docker run --rm --network api-gateway-project_backend curlimages/curl http://inventory-service:8082/health ` | 200 body from inventory-service  | exit code 0 {"service":"inventory-service","status":"UP","time":"2026-12-13T12:13:10.351606895Z"}  | **PASS** |
| T17 | inventory-service stopped: gateway returns a controlled error  | `docker compose stop inventory-service; curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/inventory ` | 502/503/504 from Kong (JSON message), reason in Kong error log  | 504, "message":"The upstream server is timing out"; log: upstream timed out (110: Connection timed out) while connecting to upstream  | **PASS** |
| T18 | order-service keeps working while inventory-service is down  | `curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/orders ` | 200 from order-service  | 200  | **PASS** |
| T19 | After restart the inventory route works again  | `docker compose start inventory-service; curl -H 'apikey: $SHOP_CLIENT_KEY' http://127.0.0.1:8000/api/inventory ` | 200, service=inventory-service  | 200, "service":"inventory-service"  | **PASS** |
| T20 | Gateway log line has time, route, service, status, latency and request ID  | `docker compose logs kong \| grep 'f6b06081-1592-42e2-9d2e-a1567a473eca#3' ` | JSON line with started_at, route_name, service_name, status, latencies, correlation_id  | route=orders-api service=order-service status=200 latency_ms=53 started_at=1797163973870  | **PASS** |
| T21 | Same request ID appears in the order-service log (gateway -> backend correlation)  | `docker compose logs order-service \| grep 'f6b06081-1592-42e2-9d2e-a1567a473eca#3' ` | backend access line with the same X-Request-ID  | GET /orders -> 200 (49 ms)  | **PASS** |
| T22 | No API key appears in any gateway or backend log  | `docker compose logs \| grep -c <each key> ` | 0 occurrences  | 0 occurrences  | **PASS** |

Raw logs of this run: tests/results/kong.log, order-service.log, inventory-service.log (git-ignored).
