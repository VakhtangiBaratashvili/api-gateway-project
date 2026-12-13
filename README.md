# API Gateway ორი მიკროსერვისისთვის (Kong, DB-less)

## 1. პროექტის მიზანი

ონლაინ მაღაზიის მცირე backend ორი დამოუკიდებელი სერვისით:

- **order-service**: შეკვეთები (`GET/POST /orders`);
- **inventory-service**: პროდუქტის მარაგი (`GET /inventory`, `PUT /inventory/{sku}`).

კლიენტი სერვისებს პირდაპირ ვერ უკავშირდება. ყველა მოთხოვნა გადის **Kong Gateway**-ზე, რომელიც:
მარშრუტიზაციას აკეთებს, ამოწმებს API key-ს, ზღუდავს მოთხოვნების სიხშირეს და წერს ლოგს (request ID-ით).
Gateway სერვისების ბიზნეს-ლოგიკას არ ცვლის: მარაგის და შეკვეთის წესები სერვისებშივე რჩება.

## 2. ხელსაწყოები და ვერსიები

| ხელსაწყო | ვერსია | სად |
|---|---|---|
| Kong Gateway (OSS) | `kong:3.9.1`, DB-less რეჟიმი | `docker-compose.yml`, `kong/kong.yml.template` |
| Docker Engine / Docker Desktop | 28.0.1 | |
| Docker Compose | v2.33.1 | |
| Java | 21 (build: `maven:3.9.12-eclipse-temurin-21`, run: `eclipse-temurin:21-jre`) | `*/Dockerfile` |
| Spring Boot | 4.2.0 (webmvc, data-jpa, validation, actuator) + Lombok | `*/pom.xml` |
| H2 Database | in-memory (Spring Boot-ის მიერ მართული ვერსია) | `*/application.properties` |
| Maven | 3.9.12 | |
| curl (ტესტებისთვის) | host-ის curl + `curlimages/curl:8.11.1` | `tests/integration-test.sh` |

კონფიგურაციის წყაროები: Kong-ის ოფიციალური დოკუმენტაცია (ბოლოს მე-12 ნაწილში).

## 3. არქიტექტურა

```
                 host (თქვენი კომპიუტერი)
  ┌──────────────────────────────────────────────────────────────────────────┐
  │  client (curl / ტესტები)                                                  │
  │        │  http://127.0.0.1:8000   (ერთადერთი ღია პორტი, მხოლოდ localhost) │
  │        ▼                                                                  │
  │  ┌──────────── network: edge ─────────────┐                               │
  │  │   kong  :8000 proxy                    │                               │
  │  │         :8001 admin → მხოლოდ კონტეინერის │                               │
  │  │                 127.0.0.1, არ ქვეყნდება │                               │
  │  └───────┬────────────────────────────────┘                               │
  │          │                                                                │
  │  ┌───────┴──── network: backend (internal: true) ───────────────────────┐ │
  │  │   kong ──► order-service:8081      kong ──► inventory-service:8082    │ │
  │  │            (პორტი არ ქვეყნდება)              (პორტი არ ქვეყნდება)        │ │
  │  └───────────────────────────────────────────────────────────────────────┘ │
  └──────────────────────────────────────────────────────────────────────────┘
```

```mermaid
flowchart LR
  C[Client] -->|"127.0.0.1:8000"| K[Kong Gateway<br/>key-auth · rate-limiting<br/>correlation-id · file-log]
  K -->|"/api/orders → /orders"| O[order-service:8081]
  K -->|"/api/inventory → /inventory"| I[inventory-service:8082]
  subgraph edge network
    K
  end
  subgraph "backend network (internal)"
    O
    I
  end
```

**ქსელის წესები**

| კომპონენტი | ქსელები | host-ზე გამოქვეყნებული პორტი |
|---|---|---|
| kong | `edge`, `backend` | `127.0.0.1:8000 → 8000` (proxy). Admin API (`8001`) უსმენს მხოლოდ კონტეინერის `127.0.0.1`-ს |
| order-service | `backend` | არცერთი |
| inventory-service | `backend` | არცერთი |

- `backend` ქსელი არის `internal: true`: მასზე არ არის port mapping და გარე ინტერნეტზე გასასვლელიც. მისი წევრები მხოლოდ Kong და ორი სერვისია.
- კლიენტი, რომელიც `edge` ქსელშია ან host-ზე, backend-ს ვერ ხედავს (ტესტები T14, T15).
- Kong-ის proxy პორტი მიბმულია `127.0.0.1`-ზე, ამიტომ ლოკალური ქსელის სხვა მოწყობილობები მას ვერ მიწვდებიან.

## 4. გარემოს გაშვება

წინაპირობები: Docker Desktop (Compose v2), bash (Linux/macOS ან Windows-ზე Git Bash), curl.

```bash
# 1) სატესტო გასაღებების შექმნა .env-ში (git-ignored). არსებულ .env-ს არ ცვლის.
bash scripts/init-env.sh

# 2) image-ების აწყობა და გაშვება; ელოდება სანამ სამივე კონტეინერი healthy გახდება
docker compose up -d --build --wait

# 3) მდგომარეობა
docker compose ps
```

სწრაფი შემოწმება:

```bash
set -a; . ./.env; set +a
curl -i http://127.0.0.1:8000/api/orders    -H "apikey: $SHOP_CLIENT_KEY"
curl -i http://127.0.0.1:8000/api/inventory -H "apikey: $SHOP_CLIENT_KEY"
curl    http://127.0.0.1:8000/health/orders
```

IntelliJ-ის HTTP Client-ით: გახსენით `requests/gateway.http` და დააჭირეთ ▶-ს სასურველი მოთხოვნის გვერდით
(environment-ის არჩევა საჭირო არ არის). ფაილის თავში განსაზღვრულია `@gateway` და `@apiKey`. რადგან `@apiKey` რეალური
სატესტო გასაღებია, `requests/gateway.http` git-ignored-ია. Repository-ში ინახება `requests/gateway.http.example`:
დააკოპირეთ `gateway.http`-ად და `__SHOP_CLIENT_KEY__` შეცვალეთ `.env`-ის `SHOP_CLIENT_KEY`-ით.

IntelliJ-დან ლოკალურად გაშვებისას: root `pom.xml` დაამატეთ Maven პროექტად. სერვისებს საკუთარი პორტები აქვთ,
ამიტომ ორივე ერთდროულად ეშვება: **order-service → 8081**, **inventory-service → 8082**
(`http://localhost:8081/orders`, `http://localhost:8082/inventory`). იგივე პორტებს იყენებენ Docker-ის შიდა ქსელშიც,
სადაც host-ზე არ ქვეყნდება. პორტის შეცვლა შეიძლება `SERVER_PORT` environment variable-ით. ლოკალური გაშვება
Gateway-ს გვერდს უვლის და მხოლოდ დეველოპმენტისთვისაა. ინტეგრაციული ტესტების წინ ლოკალური ეგზემპლარები
გააჩერეთ, თორემ T14 მათ backend-ის "პირდაპირ წვდომად" დაითვლის.

## 5. Gateway Service / Route კონფიგურაცია

ფაილი: [`kong/kong.yml.template`](kong/kong.yml.template). DB-less რეჟიმში Kong მთელ კონფიგურაციას ამ ფაილიდან
კითხულობს. Admin API მხოლოდ კითხვისთვის გამოდგება და საჯაროდ არ არის ხელმისაწვდომი.

| Kong Service | Upstream URL | Route | Path | მეთოდები | strip_path | მაგალითი |
|---|---|---|---|---|---|---|
| `order-service` | `http://order-service:8081/orders` | `orders-api` | `/api/orders` | GET, POST | true | `/api/orders/1` → `/orders/1` |
| `inventory-service` | `http://inventory-service:8082/inventory` | `inventory-api` | `/api/inventory` | GET, PUT | true | `/api/inventory/SKU-1003` → `/inventory/SKU-1003` |
| `order-service-health` | `http://order-service:8081/health` | `orders-health` | `/health/orders` | GET | true | `/health/orders` → `/health` |
| `inventory-service-health` | `http://inventory-service:8082/health` | `inventory-health` | `/health/inventory` | GET | true | `/health/inventory` → `/health` |

**რატომ ასე**

- **Path-ის ქცევა:** `strip_path: true` აშორებს გარე prefix-ს (`/api/orders`), ხოლო Service-ის path (`/orders`) ემატება
  წინ. ასე სერვისებმა Gateway-ის გარე URL-ის სქემა არ უნდა იცოდნენ, და Gateway-ის გარე API-ის შეცვლა სერვისების კოდს
  არ ეხება. `preserve_host: false`: backend იღებს თავის შიდა host-ს.
- **მეთოდები:** Route ღიაა მხოლოდ იმ მეთოდებისთვის, რასაც სერვისი რეალურად ემსახურება. დანარჩენზე
  (მაგ. `DELETE /api/orders/1`) Kong აბრუნებს `404 no Route matched` და მოთხოვნა backend-მდე არ მიდის (T11).
- **Health route-ები** ცალკეა და key-ს არ ითხოვს, რომ მონიტორინგმა გასაღების გარეშე შეძლოს შემოწმება. ისინი მხოლოდ
  `{"service":..., "status":"UP"}`-ს აბრუნებენ და ზღუდავს IP-ზე დაფუძნებული rate limit (60/წთ).
- **განსხვავებული პასუხი:** ყველა პასუხს აქვს ველი `"service": "order-service"` ან `"inventory-service"`, საიდანაც ჩანს,
  რომელ backend-ზე მივიდა მოთხოვნა.
- **Timeout-ები:** `connect_timeout` 2 წმ, read/write 5 წმ, `retries: 1`. გათიშული backend-ის შემთხვევაში კლიენტი სწრაფად
  იღებს კონტროლირებად შეცდომას.

## 6. ავტორიზაცია და სატესტო გასაღები

- Plugin: **key-auth**. ჩართულია `order-service` და `inventory-service` Service-ებზე (ანუ ორივე API route-ზე), health
  route-ებზე არა.
- გასაღები მიიღება მხოლოდ header-ით: `apikey: <key>`. `key_in_query: false` და `key_in_body: false`, რადგან URL-ში
  გასაღები ადვილად ხვდება ლოგებში, ბრაუზერის ისტორიაში და proxy-ებში. `hide_credentials: true`: Kong გასაღებს
  backend-ს აღარ უგზავნის.
- Consumer-ები:
  - `shop-client`: ძირითადი სატესტო კლიენტი;
  - `ratelimit-tester`: ცალკე კლიენტი მხოლოდ rate limit ტესტისთვის, რომ ლიმიტის ამოწურვამ სხვა ტესტებზე არ იმოქმედოს.
- **საიდუმლოებების მიწოდება:** გასაღებები ინახება მხოლოდ `.env`-ში (`.gitignore`-შია). `scripts/init-env.sh` ქმნის
  შემთხვევით 48-სიმბოლოიან hex გასაღებებს. Compose მათ Kong-ს environment variable-ებად გადასცემს.
  `kong/render-and-start.sh` კონტეინერის შიგნით, `/tmp/kong.yml`-ში ცვლის `__SHOP_CLIENT_KEY__` placeholder-ს და მერე
  უშვებს Kong-ს. Repository-ში მხოლოდ template და `.env.example` (placeholder-ებით) ინახება.

| შემთხვევა | მოსალოდნელი სტატუსი | Kong-ის პასუხი |
|---|---|---|
| სწორი key | 200/201 (backend-ის პასუხი) | |
| key არ არის | **401** | `{"message":"No API key found in request"}` |
| არასწორი key | **401** | `{"message":"Unauthorized"}` (Kong 3.x; ძველი ვერსიები 403-ს აბრუნებდნენ) |
| key query string-ში | **401** | query-ში key არ მიიღება |

## 7. Rate limit და ტესტი

- Plugin: **rate-limiting**. API Service-ებზე: `minute: 10`, `limit_by: consumer`, `policy: local`.
  ანუ **თითო consumer-ს თითო Service-ზე (orders / inventory) წუთში 10 მოთხოვნა** აქვს. Health route-ებზე: 60/წთ IP-ზე.
- გადაჭარბებისას: **HTTP 429** `{"message":"API rate limit exceeded"}` და header-ები `RateLimit-Limit`,
  `RateLimit-Remaining: 0`, `RateLimit-Reset`, `Retry-After`, `X-RateLimit-Limit-Minute`.
- **რატომ 10/წთ:** სასწავლო გარემოში ლიმიტის გადაჭარბება რამდენიმე წამში უნდა ჩანდეს (13 მოთხოვნა), და ამავე დროს
  ნორმალური ტესტების ნაკადი (თითო კლიენტზე ~4 მოთხოვნა თითო Service-ზე) ლიმიტში ეტევა. რეალურ სისტემაში მნიშვნელობა
  დატვირთვის გაზომვისა და backend-ის გამტარუნარიანობის მიხედვით აირჩევა.
- **`limit_by: consumer`:** ლიმიტი კლიენტზეა მიბმული და არა IP-ზე, ამიტომ NAT-ის უკან მყოფი სხვადასხვა კლიენტი
  ერთმანეთს არ ზღუდავს. ერთი კლიენტის ლიმიტის ამოწურვა სხვაზე არ მოქმედებს (T13).

**Counter-ის სტრატეგიის შეზღუდვა.** `policy: local` counter-ს ინახავს Kong-ის კვანძის მეხსიერებაში (nginx shared dict,
საერთო ამ კვანძის worker-ებისთვის). ერთ კვანძზე ეს ზუსტი და სწრაფია, და გარე დამოკიდებულებას არ საჭიროებს. მაგრამ:

- Kong-ის რესტარტისას counter-ები ნულდება;
- თუ Gateway N ეგზემპლარად გაეშვება load balancer-ის უკან, თითოეულს საკუთარი counter აქვს და კლიენტს რეალურად
  `N × 10` მოთხოვნა/წთ შეუძლია, ან არათანაბრად, იმის მიხედვით, რომელ კვანძზე მოხვდება.

ამიტომ განაწილებულ Gateway-ებს **საერთო counter** სჭირდებათ: `policy: redis` (ყველა კვანძი ერთ Redis-ში ითვლის)
ან `cluster` (DB რეჟიმში). ამის ფასი ყოველ მოთხოვნაზე ქსელური გამოძახება და დამატებითი კომპონენტია, რომლის
გათიშვისთვისაც უნდა გადაწყდეს ქცევა (`fault_tolerant: true` ნიშნავს, რომ counter-ის საცავის შეცდომისას მოთხოვნა
მაინც გაივლის).

## 8. ლოგები და მოთხოვნის კავშირი backend-თან

- **correlation-id** plugin (global): ყველა მოთხოვნას ანიჭებს `X-Request-ID`-ს (`uuid#counter`), უგზავნის backend-ს
  და უბრუნებს კლიენტს (`echo_downstream`).
- **file-log** plugin (global): ერთი JSON ხაზი თითო მოთხოვნაზე Kong-ის stdout-ში (`docker compose logs kong`).
  ჩაიწერება: `started_at` (დრო, ms), `route_name`, `service_name`, `consumer_name`, `response.status`,
  `upstream_status`, `latencies` (`request` სრული, `proxy` backend, `kong` Gateway-ის საკუთარი), `correlation_id`,
  `upstream_uri`.
- **რა არ იწერება:** `apikey`, `authorization`, `cookie` header-ები და query string. `request.uri`/`url`/`upstream_uri`
  იწერება მხოლოდ path-ით, რადგან კლიენტმა query-ში შეიძლება შეცდომით გასაღები ან პირადი მონაცემი ჩაწეროს.
  ამას ამოწმებს T22 (ყველა ლოგში გასაღების ძებნა). Kong-ის nginx access log გამორთულია
  (`KONG_PROXY_ACCESS_LOG=off`), რადგან მას file-log ცვლის.
- **Backend:** თითოეულ სერვისს აქვს `RequestIdFilter`, რომელიც `X-Request-ID`-ს ლოგის MDC-ში სვამს და წერს მხოლოდ
  მეთოდს, path-ს, სტატუსს და ხანგრძლივობას.

მაგალითი: ერთი მოთხოვნის კვალი.

```bash
RID=$(curl -s -D - -o /dev/null http://127.0.0.1:8000/api/orders -H "apikey: $SHOP_CLIENT_KEY" | tr -d '\r' | awk -F': ' 'tolower($1)=="x-request-id"{print $2}')
docker compose logs --no-log-prefix kong          | grep -F "$RID"
docker compose logs --no-log-prefix order-service | grep -F "$RID"
```

```
kong:          {"started_at":1797161518635,"route_name":"orders-api","service_name":"order-service","consumer_name":"shop-client","response":{"status":200,...},"latencies":{"request":4,"proxy":3,"kong":1},"correlation_id":"414d29f2-...#7","upstream_uri":"/orders",...}
order-service: 2026-12-13T11:31:58Z INFO [requestId=414d29f2-...#7] ... access : GET /orders -> 200 (3 ms)
```

Backend-ის გათიშვისას მიზეზი ჩანს Kong-ის error log-ში, მაგალითად
`upstream timed out (110: Connection timed out) while connecting to upstream` (T17).

## 9. ინტეგრაციული ტესტები

```bash
bash tests/integration-test.sh
```

სკრიპტი Gateway-ის გავლით ამოწმებს მატრიცის ყველა სცენარს, დროებით აჩერებს `inventory-service`-ს და ბოლოს ისევ
აღადგენს. შედეგი: `tests/results/test-report.md` (მოსალოდნელი და ფაქტობრივი შედეგები, ბრძანებები). ამ გაშვების
ლოგები ინახება `tests/results/*.log`-ში (git-ignored). გასაღებები ანგარიშში და ეკრანზე არასოდეს იბეჭდება.
ტესტის განმეორებით გასაშვებად ერთ წუთში ორჯერ მეტჯერ ნუ გაუშვებთ, რადგან rate limit-ის ფანჯარა 1 წუთია.

### მოთხოვნებისა და ტესტების მატრიცა (ბოლო გაშვება: 22/22 PASS)

| შემოწმება | მოსალოდნელი ქცევა | ფაქტობრივი შედეგი |
|---|---|---|
| `GET /api/orders` (სწორი key) | order-service-მდე მიდის, პასუხში `service=order-service` | 200, `"service":"order-service"`, `X-Request-ID` (T03); `POST` → 201 (T04) |
| `GET /api/inventory` (სწორი key) | inventory-service-მდე მიდის | 200, `"service":"inventory-service"` (T05); `PUT /api/inventory/SKU-1003` → 200, quantity=12 (T06) |
| Health endpoint-ები | 200, `status=UP` | `/health/orders`, `/health/inventory` → 200 (T01, T02) |
| key არ არის | backend-მდე არ მიდის, უარყოფა | 401 `No API key found in request` (T07) |
| key არასწორია | backend-მდე არ მიდის, უარყოფა | 401 `Unauthorized` (T08); key query-ში → 401 (T09) |
| Rate limit გადაჭარბებულია (10/წთ) | 10 მოთხოვნის შემდეგ 429 + header-ები | `200×10, 429×3`, `RateLimit-Remaining=0`, `Retry-After` (T12); სხვა consumer → 200 (T13) |
| უცნობი path | 404 | 404 `no Route matched with those values` (T10); დაუშვებელი მეთოდი → 404 (T11) |
| Backend მიუწვდომელია | კონტროლირებადი შეცდომა, მიზეზი ლოგში, აღდგენის შემდეგ მუშაობს | 504 `The upstream server is timing out`, ლოგში `upstream timed out` (T17); orders ამ დროს 200 (T18); რესტარტის შემდეგ 200 (T19) |
| პირდაპირი წვდომა backend-ზე | კლიენტს წვდომა არ აქვს | host `127.0.0.1:8080/8081/8082` → connection refused, პორტი არ ქვეყნდება (T14); `edge` ქსელიდან → timeout (T15); შიდა ქსელიდან (Kong-ის მხარე) → 200 (T16) |
| ლოგები | დრო, route/service, სტატუსი, latency, request ID; გასაღების გარეშე | JSON ხაზი ყველა ველით (T20), იგივე request ID backend-ის ლოგში (T21), გასაღები ლოგებში 0-ჯერ (T22) |

Backend-ის გათიშვისას სტატუსი შეიძლება 502/503/504 იყოს, იმის მიხედვით, Kong-ის DNS cache-ში ძველი IP ჯერ
კიდევ არის (504/502, კავშირი ვერ მყარდება) თუ სახელი უკვე აღარ იხსნება (503 `name resolution failed`). ტესტი სამივეს
კონტროლირებად შეცდომად მიიჩნევს.

## 10. შეზღუდვები

- თითოეული სერვისი იყენებს საკუთარ in-memory H2 ბაზას: რესტარტის შემდეგ შეკვეთები და მარაგი საწყის მდგომარეობას
  უბრუნდება (`DataInitializer`). რეალურ გარემოში თითო სერვისს საკუთარი მუდმივი ბაზა (მაგ. PostgreSQL) ექნებოდა.
- Rate limit counter ლოკალურია (იხ. ნაწილი 7). Gateway ერთ ეგზემპლარად მუშაობს.
- Gateway-ზე მხოლოდ HTTP (TLS არა). ეს ლოკალური სასწავლო გარემოა: პორტი მიბმულია `127.0.0.1`-ზე.
  რეალურ გარემოში საჭიროა HTTPS და გასაღებების საიდუმლოებების მენეჯერში (Vault და ა.შ.) შენახვა.
- API key ამოწმებს კლიენტის აპლიკაციას და არა მომხმარებელს. მომხმარებლის დონეზე წვდომისთვის საჭირო იქნება JWT/OAuth2.
- Route-ები prefix-ით ემთხვევა: `/api/ordersX`-იც `orders-api` route-ზე მოხვდება და backend 404-ს დააბრუნებს.
- Windows-ზე სკრიპტები Git Bash-ით უნდა გაეშვას.

## 11. გაჩერება და გასუფთავება

```bash
docker compose down                     # კონტეინერები და ქსელები
docker compose down --rmi local -v      # + აწყობილი image-ები და volume-ები
rm -f tests/results/*.log               # ტესტის ლოგები
# სურვილისამებრ: rm .env  (შემდეგ გაშვებაზე scripts/init-env.sh ახალ გასაღებებს შექმნის)
```

## 12. ოფიციალური წყაროები

- Kong Gateway: Getting Started: https://developer.konghq.com/gateway/get-started/
- DB-less და declarative კონფიგურაცია: https://developer.konghq.com/gateway/db-less-mode/
- Services: https://developer.konghq.com/gateway/entities/service/
- Routes: https://developer.konghq.com/gateway/entities/route/
- Key Auth plugin: https://developer.konghq.com/plugins/key-auth/
- Rate Limiting plugin: https://developer.konghq.com/plugins/rate-limiting/
- Correlation ID plugin: https://developer.konghq.com/plugins/correlation-id/
- File Log plugin: https://developer.konghq.com/plugins/file-log/
- Docker Compose networks (`internal`): https://docs.docker.com/reference/compose-file/networks/

## პროექტის სტრუქტურა

```
.
├── docker-compose.yml          # 3 სერვისი, 2 ქსელი, მხოლოდ 127.0.0.1:8000 ღიაა
├── kong/
│   ├── kong.yml.template       # Kong declarative config (Services, Routes, plugins, Consumers)
│   └── render-and-start.sh     # .env-დან გასაღებების ჩასმა და Kong-ის გაშვება
├── order-service/              # Spring Boot, Dockerfile
├── inventory-service/          # Spring Boot, Dockerfile
├── scripts/init-env.sh         # .env სატესტო გასაღებებით
├── tests/integration-test.sh   # ინტეგრაციული ტესტები → tests/results/test-report.md
├── .env.example                # placeholder-ები (რეალური .env git-ignored)
└── pom.xml                     # aggregator (IDE-სთვის: ორივე მოდული ერთ პროექტში)
```

### სერვისების კოდის სტრუქტურა

ორივე სერვისი კლასიკური ფენოვანი Spring Boot არქიტექტურითაა აწყობილი
(`controller → service → repository → entity`):

```
order-service/src/main/java/ge/tsu/order/order_service/
├── OrderServiceApplication.java
├── controller/   OrderController (/orders), HealthController (/health)
├── service/      OrderService (interface), OrderServiceImpl (@Service, @Transactional)
├── repository/   OrderRepository (Spring Data JpaRepository)
├── entity/       Order (@Entity, ცხრილი orders), OrderStatus
├── dto/          CreateOrderRequest (validation), OrderResponse, ApiResponse, ErrorResponse
├── exception/    OrderNotFoundException, GlobalExceptionHandler (@RestControllerAdvice)
├── config/       DataInitializer (საწყისი მონაცემები)
└── filter/       RequestIdFilter (X-Request-ID → ლოგი)

inventory-service/src/main/java/ge/tsu/inventory/inventory_service/
├── controller/   InventoryController (/inventory), HealthController
├── service/      InventoryService, InventoryServiceImpl
├── repository/   InventoryItemRepository
├── entity/       InventoryItem (@Entity, PK = sku)
├── dto/          UpdateStockRequest, InventoryItemResponse, ApiResponse, ErrorResponse
├── exception/    InventoryItemNotFoundException, GlobalExceptionHandler
├── config/       DataInitializer
└── filter/       RequestIdFilter
```

- Controller მხოლოდ HTTP-ს ამუშავებს და DTO-ებს აბრუნებს. Entity-ები API-ში პირდაპირ არ ჩანს.
- ბიზნეს-ლოგიკა და ტრანზაქციები service ფენაშია, მონაცემებთან წვდომა კი repository-ში.
- ყველა პასუხი ერთ ფორმატშია: `{"service": "order-service", "data": {...}}`. შეცდომები:
  `{"service": ..., "status": 404, "error": "order 999 not found", "fields": {}}`, ვალიდაციის შეცდომისას (400)
  `fields`-ში ჩამოთვლილია არასწორი ველები.
- Unit ტესტები: `OrderServiceImplTest`, `InventoryServiceImplTest` (Mockito). გაშვება root-იდან: `mvn verify`.
