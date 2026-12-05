# DDoS lab: a shared target, everyone's Grafana, and a flood-then-defend demo

> **A separate lab.** It isn't part of the Rivan Console setup. The target app runs on the
> instructor's own Ubuntu machine (a VM is fine).

**Who does what:**

| | Instructor | Students |
|---|---|---|
| Builds | The **target**: a small inventory app (PostgreSQL, Flask API, nginx phone page) and a Grafana for the projector. Part A | Their **own Grafana**, connected to the instructor's database, with panels they build by hand. Part B |
| During the demo | Turns the rate limit on | Tap the phone remote, then **flood the target** with a load-testing tool. Part C |
| Sees | The projector dashboard | The same traffic on **their own** dashboard |

**How every student's Grafana shows the same flood:** Grafana doesn't receive the flood itself. The
app writes **one row per request** into a `requests` table in its PostgreSQL database: time, method,
status (200 or 429), caller and response time. Every Grafana in the room reads that **same table**
every 5 seconds, using a read-only login. A phone tap or a flood from any student adds rows, and
every dashboard shows it at once. When the instructor turns the rate limit on, the rows turn into
`429`s on every dashboard too.

```
  Phones (taps) ──┐
  Student floods ─┼── HTTP :8080 ──▶  INSTRUCTOR MACHINE
                  │                   nginx :8080 ─▶ Flask API ─▶ PostgreSQL :5432
                  │                                  (1 row per request)    ▲
                  │                                                         │ read-only
     ┌────────────┴──────────┬──────────────────────┬──────────────────────┤ every 5 s
 Student 1's Grafana   Student 2's Grafana   …   Instructor's Grafana (projector)
```

> The flood is **HTTP requests** (Apache Bench), not `ping`. A normal ping never reaches the app,
> so it would never show up in Grafana. Real attacks on web apps work the same way: they flood
> the app with requests.

**It works when everyone is on the same Wi-Fi (or LAN), provided that:**

| Requirement | Why |
|---|---|
| The Wi-Fi lets devices reach each other (no *client isolation*) | Students' Grafana and load tests talk to the instructor machine directly |
| The instructor machine is reachable on **8080** (the app) and **5432** (the database) | Load tests and phones use 8080; every Grafana reads 5432 |
| Its firewall allows those ports | On the instructor laptop Windows Firewall is off; on others, allow 8080 and 5432 |
| Each student's Grafana runs where it can reach the instructor's IP | A Docker container on the student's VM (Part B) goes out through VMware NAT to the Wi-Fi: fine |

Part A step 8 shows how to make the instructor machine reachable and test all of this from one
student PC before class.

**Time:** instructor ~45 minutes (before class); students ~40 minutes in class.

---

## At a glance

| Item | Value |
|---|---|
| Instructor address (`<instructor-ip>` below) | the instructor machine's address **on the Wi-Fi** (Part A step 8) |
| Project folder (instructor) | `~/inventory-lab` |
| Phone remote | `http://<instructor-ip>:8080` |
| Instructor's Grafana | `http://<instructor-ip>:3000` (or the forwarded port, step 8), `admin` / `C1sc0123` |
| Database for students' Grafana | `<instructor-ip>:5432`, database `inventory`, user **`grafana_ro`**, password **`readonly`** (read-only) |
| Database owner (instructor only) | user `lab`, password `labpass` |
| Student's own Grafana | `http://<student-vm-nat-ip>:3000`, `admin` / `C1sc0123` |

```
 PC browser  :5000 ───┐                 Instructor machine (Docker, ~/inventory-lab)
 Phone       :8080 ───┤   GET/POST/     ┌──────────────────────────────────────────────┐
                      ├── PUT/DELETE ──▶│ phone  nginx :8080 ─┐                          │
                      │                 │                     ▼                          │
                      │                 │ api  Flask :5000 ──INSERT/SELECT/UPDATE/DELETE─┐│
 Grafana     :3000 ◀──┘                 │   │ every call ─────────────────────────────┐ ▼│
 (dashboard, 5s)                        │   └──────────────▶ db  PostgreSQL :5432 ◀────┘  │
                                        │ grafana :3000 ── SELECT items + requests, 5s ───┘
                                        └──────────────────────────────────────────────┘
```

| UI / phone action | HTTP request | SQL it runs | Dashboard within 5 s |
|---|---|---|---|
| **Refresh** / GET | `GET /api/items` | `SELECT … FROM items` | a request row; traffic panels tick |
| **Add** | `POST /api/items` | `INSERT INTO items …` | totals up, new row |
| **Update** | `PUT /api/items/<id>` | `UPDATE items SET …` | quantity changes |
| **Delete** | `DELETE /api/items/<id>` | `DELETE FROM items WHERE id=…` | totals down, row gone |
| any of the above | — | `INSERT INTO requests …` | requests/sec and response-time panels move |

> **Talk point:** the app and Grafana never talk to each other. They share one database. The app
> writes (stock *and* a log of every request); the dashboards read. That's how most monitoring works.

---

# Part A. Instructor: the target app (before class)

**You need:** an Ubuntu 24.04 machine with internet. A VM on the instructor laptop is fine; set it
up like this.

### A0. Set up the instructor VM

**ISO:** `ubuntu-24.04.5-live-server-amd64.iso` (Ubuntu Server 24.04.5 LTS, 64-bit PC, 3.8 GB). On the
instructor laptop it's already at `D:\__RivanVMs\CloudPlus\ubuntu-24.04.5-live-server-amd64.iso`.
Elsewhere, download it from https://releases.ubuntu.com/24.04.5/ (the **live-server-amd64** file).
Use the **Server** image, not Desktop, and not 26.04.

**Create the VM:** VMware Workstation Pro → **File → New Virtual Machine → Typical** → the ISO → name
`DDoS-Target` → disk **30 GB** → **Customize Hardware**:

| Setting | Value |
|---|---|
| Memory | **4 GB** (2 GB minimum) |
| Processors | **2** or more |
| Network Adapter | **NAT** for step 8 way A (recommended), or **Bridged to the Wi-Fi adapter** for way B |

**Install Ubuntu:**

| Screen | Choose |
|---|---|
| Language / keyboard | English, English (US), *Continue without updating* |
| Network | leave it on **DHCP** (the address comes from VMware NAT, or from the Wi-Fi with way B) |
| Proxy / mirror | empty; wait for the mirror test to pass |
| Storage | Use an entire disk, **untick** *Set up this disk as an LVM group* |
| Profile | name `Rivan`, server `ddos-target`, user `rivan`, password `C1sc0123` |
| Ubuntu Pro | Skip for now |
| SSH | tick **Install OpenSSH server** |
| Snaps | none (not *docker*) |

**Reboot Now**, log in as `rivan`, and note the VM's address (`<vm-nat-ip>` below):

```bash
ip -br a            # ens33  UP  208.8.8.x/24 (on the instructor laptop's VMware NAT)  ← the VM's address
ping -c 2 8.8.8.8   # internet
```

**Install Docker:**

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER
exit                                 # log out and back in so "docker" works without sudo
docker --version && docker compose version
```

From here on you can work from SecureCRT: `ssh rivan@<vm-nat-ip>`.

> Before you zip or copy this VM, untick **VM → Settings → CD/DVD → Connected** and **Connect at
> power on**, so the copy doesn't look for the ISO on another PC.

Steps 1 to 7 build the app; step 8 makes it reachable from the Wi-Fi; step 9 is the projector
dashboard.

## 1. Check the VM

In SecureCRT (or the VMware console):

```bash
ping -c 3 google.com        # internet, needed to download the images
docker --version
docker compose version
sudo ss -tlnp | grep -E ':(3000|5000|5432|8080) '     # no output = all four ports are free
```

| Result | Fix |
|---|---|
| `ping` fails | Fix the machine's network first: `ip -br a`, `ip route` |
| `docker: command not found` | Install Docker (see *You need* at the top) |
| `permission denied ... docker.sock` | `exit` and reconnect, so the docker group applies |
| A line for port 3000, 5000 or 8080 | Something already uses it. `docker ps` shows what. Stop it, or change the **left** port number in step 3 |

## 2. Create the project folder

```bash
mkdir -p ~/inventory-lab/{db,app/static,phone/html,grafana/provisioning/datasources,grafana/provisioning/dashboards,grafana/dashboards}
cd ~/inventory-lab
```

At the end of step 6 the folder holds these files:

```
inventory-lab/
├── docker-compose.yml                              runs db, api, phone, grafana
├── loadtest.sh                                     the instructor's traffic test (step 10)
├── db/init.sql                                     items + requests tables
├── app/
│   ├── Dockerfile                                  builds the API image
│   ├── requirements.txt                            Python packages
│   ├── app.py                                      GET / POST / PUT / DELETE + request log
│   └── static/index.html                           the PC web UI
├── phone/
│   ├── default.conf                                nginx :8080, forwards /api/ to the API
│   └── html/index.html                             the phone remote
└── grafana/
    ├── provisioning/datasources/postgres.yml       connects Grafana to the database
    ├── provisioning/dashboards/provider.yml        loads dashboards from a folder
    └── dashboards/inventory.json                   stock + traffic dashboard
```

Create every file with `nano <path>`, paste, then **Ctrl+O**, **Enter**, **Ctrl+X**. Run all `nano`
commands from `~/inventory-lab`.

---

## 3. The database, Grafana and the stack (Docker Compose)

### 3.1 `docker-compose.yml`

```bash
nano docker-compose.yml
```

```yaml
services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: lab
      POSTGRES_PASSWORD: labpass
      POSTGRES_DB: inventory
    volumes:
      - dbdata:/var/lib/postgresql/data
      - ./db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro
    ports:
      - "5432:5432"         # students' Grafana reads the database here (read-only login)
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U lab -d inventory"]
      interval: 5s
      retries: 10
    restart: unless-stopped

  api:
    build: ./app
    environment:
      DATABASE_URL: postgresql://lab:labpass@db:5432/inventory
    ports:
      - "5000:5000"
    depends_on:
      db:
        condition: service_healthy
    restart: unless-stopped

  # Phone page on port 8080. Serves the remote and forwards /api/ to the API,
  # adding each phone's address so Grafana can tell the phones apart.
  phone:
    image: nginx:1.27-alpine
    ports:
      - "8080:8080"
    volumes:
      - ./phone/default.conf:/etc/nginx/conf.d/default.conf:ro
      - ./phone/html:/usr/share/nginx/html:ro
    depends_on:
      - api
    restart: unless-stopped

  grafana:
    image: grafana/grafana:11.3.0
    environment:
      GF_SECURITY_ADMIN_USER: admin
      GF_SECURITY_ADMIN_PASSWORD: C1sc0123
    ports:
      - "3000:3000"
    volumes:
      - grafana-data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
      - ./grafana/dashboards:/var/lib/grafana/dashboards:ro
    depends_on:
      db:
        condition: service_healthy
    restart: unless-stopped

volumes:
  dbdata:
  grafana-data:
```

The database's port **5432** is published so the **students' Grafana** can read it. They log in as
`grafana_ro`, which can only read (step 3.2). The `api` and the instructor's `grafana` reach it
inside Docker by the name `db`. The API's port 5000 is published so you can test it directly; the
phones and the load tests go through nginx on 8080.

### 3.2 `db/init.sql`

PostgreSQL runs this once, the first time the `dbdata` volume is empty. It creates **two** tables:
`items` (the stock) and `requests` (one row per API call — the traffic the dashboard graphs), and
the read-only login **`grafana_ro`** / **`readonly`** for the students. It can `SELECT` from the two
tables; inserts, deletes, drops and new tables are refused, so no Grafana query can change the
instructor's data.

> Already ran the stack before this line existed? `init.sql` only runs on an empty volume, so add
> the login by hand once:
> `docker compose exec db psql -U lab -d inventory -c "CREATE ROLE grafana_ro LOGIN PASSWORD 'readonly'; GRANT CONNECT ON DATABASE inventory TO grafana_ro; GRANT USAGE ON SCHEMA public TO grafana_ro; GRANT SELECT ON items, requests TO grafana_ro;"`

```bash
nano db/init.sql
```

```sql
CREATE TABLE IF NOT EXISTS items (
    id         SERIAL PRIMARY KEY,
    name       TEXT        NOT NULL,
    category   TEXT        NOT NULL,
    quantity   INTEGER     NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- One row per API request. Grafana turns this into the traffic panels.
CREATE TABLE IF NOT EXISTS requests (
    id          BIGSERIAL   PRIMARY KEY,
    ts          TIMESTAMPTZ NOT NULL DEFAULT now(),
    method      TEXT        NOT NULL,
    path        TEXT        NOT NULL,
    status      INTEGER     NOT NULL,
    client_ip   TEXT        NOT NULL,
    client_name TEXT        NOT NULL DEFAULT '',
    source      TEXT        NOT NULL,
    duration_ms INTEGER     NOT NULL
);
CREATE INDEX IF NOT EXISTS requests_ts_idx ON requests (ts);

-- Read-only login for the students' Grafana: can read the two tables, nothing else.
CREATE ROLE grafana_ro LOGIN PASSWORD 'readonly';
GRANT CONNECT ON DATABASE inventory TO grafana_ro;
GRANT USAGE ON SCHEMA public TO grafana_ro;
GRANT SELECT ON items, requests TO grafana_ro;

INSERT INTO items (name, category, quantity) VALUES
    ('Catalyst 2960 switch', 'network', 4),
    ('ISR 4321 router',      'network', 2),
    ('Raspberry Pi 5',       'compute', 6),
    ('1 TB SSD',             'storage', 3);
```

### 3.3 Grafana data source: `grafana/provisioning/datasources/postgres.yml`

```bash
nano grafana/provisioning/datasources/postgres.yml
```

```yaml
apiVersion: 1

datasources:
  - name: Inventory DB
    uid: inventory-db
    type: grafana-postgresql-datasource
    url: db:5432
    user: lab
    secureJsonData:
      password: labpass
    jsonData:
      database: inventory
      sslmode: disable
      postgresVersion: 1500
    isDefault: true
```

### 3.4 Dashboard loader: `grafana/provisioning/dashboards/provider.yml`

```bash
nano grafana/provisioning/dashboards/provider.yml
```

```yaml
apiVersion: 1

providers:
  - name: lab
    folder: Lab
    type: file
    allowUiUpdates: true
    options:
      path: /var/lib/grafana/dashboards
```

### 3.5 The dashboard: `grafana/dashboards/inventory.json`

Nine panels, refreshed every 5 seconds. The top row are the numbers you watch during the DDoS demo
(requests/sec, rejected 429s); the middle row is the live traffic; the bottom is the stock. Step 9.4
shows how to build a panel by hand.

```bash
nano grafana/dashboards/inventory.json
```

```json
{
  "uid": "lab-inventory",
  "title": "Lab Inventory",
  "refresh": "5s",
  "time": { "from": "now-15m", "to": "now" },
  "schemaVersion": 39,
  "panels": [
    {
      "id": 1,
      "type": "stat",
      "title": "Items",
      "gridPos": { "x": 0, "y": 0, "w": 6, "h": 5 },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT count(*) AS items FROM items"
        }
      ]
    },
    {
      "id": 2,
      "type": "stat",
      "title": "Total quantity",
      "gridPos": { "x": 6, "y": 0, "w": 6, "h": 5 },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT COALESCE(sum(quantity), 0) AS quantity FROM items"
        }
      ]
    },
    {
      "id": 3,
      "type": "stat",
      "title": "Requests / sec (last 1 min)",
      "gridPos": { "x": 12, "y": 0, "w": 6, "h": 5 },
      "fieldConfig": { "defaults": { "unit": "reqps", "thresholds": { "steps": [
        { "color": "green", "value": null }, { "color": "orange", "value": 20 }, { "color": "red", "value": 50 }
      ] } } },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT count(*)::float / 60 AS rps FROM requests WHERE ts > now() - interval '1 minute'"
        }
      ]
    },
    {
      "id": 4,
      "type": "stat",
      "title": "Rejected (429) last 1 min",
      "gridPos": { "x": 18, "y": 0, "w": 6, "h": 5 },
      "fieldConfig": { "defaults": { "thresholds": { "steps": [
        { "color": "green", "value": null }, { "color": "red", "value": 1 }
      ] } } },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT count(*) AS rejected FROM requests WHERE status = 429 AND ts > now() - interval '1 minute'"
        }
      ]
    },
    {
      "id": 5,
      "type": "timeseries",
      "title": "Requests per second by method",
      "gridPos": { "x": 0, "y": 5, "w": 12, "h": 9 },
      "fieldConfig": { "defaults": { "unit": "reqps", "custom": { "drawStyle": "line", "fillOpacity": 20, "stacking": { "mode": "normal" } } } },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "time_series",
          "rawQuery": true,
          "rawSql": "SELECT date_trunc('second', ts) AS time, method AS metric, count(*) AS value FROM requests WHERE $__timeFilter(ts) GROUP BY 1, 2 ORDER BY 1"
        }
      ]
    },
    {
      "id": 6,
      "type": "timeseries",
      "title": "Response time (ms, avg & p95 per 5s)",
      "gridPos": { "x": 12, "y": 5, "w": 12, "h": 9 },
      "fieldConfig": { "defaults": { "unit": "ms", "custom": { "drawStyle": "line", "fillOpacity": 10 } } },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "time_series",
          "rawQuery": true,
          "rawSql": "SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'avg' AS metric, avg(duration_ms) AS value FROM requests WHERE $__timeFilter(ts) GROUP BY 1 UNION ALL SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'p95' AS metric, percentile_cont(0.95) WITHIN GROUP (ORDER BY duration_ms) AS value FROM requests WHERE $__timeFilter(ts) GROUP BY 1 ORDER BY 1"
        }
      ]
    },
    {
      "id": 7,
      "type": "barchart",
      "title": "Quantity by category",
      "gridPos": { "x": 0, "y": 14, "w": 12, "h": 8 },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT category, sum(quantity) AS quantity FROM items GROUP BY category ORDER BY category"
        }
      ]
    },
    {
      "id": 8,
      "type": "table",
      "title": "Top callers (last 5 min)",
      "gridPos": { "x": 12, "y": 14, "w": 12, "h": 8 },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT COALESCE(NULLIF(client_name, ''), client_ip) AS caller, count(*) AS requests, sum((status >= 400)::int) AS errors FROM requests WHERE ts > now() - interval '5 minutes' GROUP BY 1 ORDER BY requests DESC LIMIT 15"
        }
      ]
    },
    {
      "id": 9,
      "type": "table",
      "title": "All items",
      "gridPos": { "x": 0, "y": 22, "w": 24, "h": 9 },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "table",
          "rawQuery": true,
          "rawSql": "SELECT id, name, category, quantity, created_at FROM items ORDER BY id DESC"
        }
      ]
    }
  ]
}
```

> `$__timeFilter(ts)` is a Grafana macro. Grafana replaces it with the time range picked at the top
> right, for example `ts BETWEEN '…' AND '…'`.

---

## 4. The API: GET, POST, PUT, DELETE + request log (Flask)

### 4.1 `app/requirements.txt`

```bash
nano app/requirements.txt
```

```text
flask==3.0.3
psycopg[binary]==3.2.3
gunicorn==23.0.0
```

### 4.2 `app/Dockerfile`

Gunicorn runs the app with several worker processes. That matters for the DDoS demo: with a fixed
number of workers, a flood of requests queues up, and the queue is what you see as rising response
time in Grafana.

```bash
nano app/Dockerfile
```

```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
EXPOSE 5000
# 4 processes x 8 threads = up to 32 requests at once. More than that wait in line,
# which is what makes a flood visible as rising response times in Grafana.
CMD ["gunicorn", "--workers", "4", "--threads", "8", "--bind", "0.0.0.0:5000", "app:app"]
```

### 4.3 `app/app.py`

Every `/api/` call is timed and written to the `requests` table by the `after_request` hook, so the
dashboard sees all traffic — from the PC UI, the phones, and the load test. `PUT` updates one item;
send only the fields you want to change.

```bash
nano app/app.py
```

```python
import os
import time

import psycopg
from flask import Flask, g, jsonify, request, send_from_directory
from psycopg.rows import dict_row

DATABASE_URL = os.environ["DATABASE_URL"]
app = Flask(__name__, static_folder="static")


def db():
    # One connection per request, opened on first use and closed in close_db().
    if "conn" not in g:
        g.conn = psycopg.connect(DATABASE_URL, row_factory=dict_row, autocommit=True)
    return g.conn


@app.teardown_appcontext
def close_db(_error):
    conn = g.pop("conn", None)
    if conn is not None:
        conn.close()


# ---- Request log: every /api/ call becomes one row in the requests table ----

@app.before_request
def start_timer():
    g.start = time.perf_counter()


@app.after_request
def log_request(response):
    if request.path.startswith("/api/"):
        # Behind the phone page, nginx passes the caller's address in X-Real-IP.
        client_ip = request.headers.get("X-Real-IP") or request.remote_addr or "?"
        client_name = request.headers.get("X-Client-Name", "").strip()[:20]
        source = request.headers.get("X-Source", "web")
        duration_ms = int((time.perf_counter() - g.get("start", time.perf_counter())) * 1000)
        try:
            db().execute(
                "INSERT INTO requests (method, path, status, client_ip, client_name, source, duration_ms) "
                "VALUES (%s, %s, %s, %s, %s, %s, %s)",
                (request.method, request.path, response.status_code,
                 client_ip, client_name, source, duration_ms),
            )
        except psycopg.Error:
            pass  # never fail a request just because logging failed
    return response


@app.get("/")
def index():
    return send_from_directory(app.static_folder, "index.html")


# GET: list every item
@app.get("/api/items")
def list_items():
    rows = db().execute(
        "SELECT id, name, category, quantity, "
        "to_char(created_at, 'YYYY-MM-DD HH24:MI:SS') AS created_at "
        "FROM items ORDER BY id DESC"
    ).fetchall()
    return jsonify(rows)


# GET: one item
@app.get("/api/items/<int:item_id>")
def get_item(item_id):
    row = db().execute(
        "SELECT id, name, category, quantity FROM items WHERE id = %s", (item_id,)
    ).fetchone()
    if row is None:
        return jsonify(error="item not found"), 404
    return jsonify(row)


def read_fields(data, partial):
    """Check the JSON body. partial=True (PUT) lets any field be left out."""
    fields = {}
    if "name" in data or not partial:
        fields["name"] = str(data.get("name", "")).strip()
        if not fields["name"]:
            return None, "name is required"
    if "category" in data or not partial:
        fields["category"] = str(data.get("category", "")).strip().lower()
        if not fields["category"]:
            return None, "category is required"
    if "quantity" in data or not partial:
        try:
            fields["quantity"] = int(data.get("quantity", 0))
        except (TypeError, ValueError):
            return None, "quantity must be a whole number"
        if fields["quantity"] < 0:
            return None, "quantity must be 0 or more"
    if not fields:
        return None, "send at least one of name, category, quantity"
    return fields, None


# POST: add an item from JSON {"name": ..., "category": ..., "quantity": ...}
@app.post("/api/items")
def create_item():
    fields, error = read_fields(request.get_json(silent=True) or {}, partial=False)
    if error:
        return jsonify(error=error), 400
    row = db().execute(
        "INSERT INTO items (name, category, quantity) VALUES (%s, %s, %s) "
        "RETURNING id, name, category, quantity",
        (fields["name"], fields["category"], fields["quantity"]),
    ).fetchone()
    return jsonify(row), 201


# PUT: update one item. Send only the fields to change, e.g. {"quantity": 7}
@app.put("/api/items/<int:item_id>")
def update_item(item_id):
    fields, error = read_fields(request.get_json(silent=True) or {}, partial=True)
    if error:
        return jsonify(error=error), 400
    row = db().execute(
        "UPDATE items SET name = COALESCE(%s, name), category = COALESCE(%s, category), "
        "quantity = COALESCE(%s, quantity) WHERE id = %s "
        "RETURNING id, name, category, quantity",
        (fields.get("name"), fields.get("category"), fields.get("quantity"), item_id),
    ).fetchone()
    if row is None:
        return jsonify(error="item not found"), 404
    return jsonify(row)


# DELETE: remove one item by id
@app.delete("/api/items/<int:item_id>")
def delete_item(item_id):
    deleted = db().execute("DELETE FROM items WHERE id = %s", (item_id,)).rowcount
    if deleted == 0:
        return jsonify(error="item not found"), 404
    return "", 204
```

> **Ask:** "Why `%s` and a tuple instead of putting the value into the SQL string?" The driver sends
> the values apart from the SQL, so a name like `x'); DROP TABLE items; --` is stored as text and
> never runs. That's how you stop SQL injection.

---

## 5. The PC web UI: `app/static/index.html`

Served by the API on port 5000. It adds, updates (Edit qty → PUT) and deletes items.

```bash
nano app/static/index.html
```

```html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Lab Inventory</title>
  <style>
    body { font-family: system-ui, sans-serif; max-width: 860px; margin: 2rem auto; padding: 0 1rem; color: #1f2937; }
    form { display: flex; flex-wrap: wrap; gap: .5rem; margin-bottom: .5rem; }
    input, select, button { font: inherit; padding: .4rem .6rem; }
    table { width: 100%; border-collapse: collapse; }
    th, td { text-align: left; padding: .4rem; border-bottom: 1px solid #e5e7eb; }
    td button { margin-right: .3rem; }
    #msg { min-height: 1.4rem; color: #b91c1c; }
  </style>
</head>
<body>
  <h1>Lab Inventory</h1>

  <form id="add">
    <input name="name" placeholder="Name" required>
    <select name="category">
      <option>network</option>
      <option>compute</option>
      <option>storage</option>
      <option>other</option>
    </select>
    <input name="quantity" type="number" min="0" value="1" required>
    <button>Add (POST)</button>
    <button type="button" id="refresh">Refresh (GET)</button>
  </form>
  <p id="msg"></p>

  <table>
    <thead>
      <tr><th>ID</th><th>Name</th><th>Category</th><th>Qty</th><th>Added</th><th></th></tr>
    </thead>
    <tbody id="rows"></tbody>
  </table>

  <script>
    const rows = document.getElementById('rows');
    const msg = document.getElementById('msg');

    function button(label, onclick) {
      const b = document.createElement('button');
      b.textContent = label;
      b.onclick = onclick;
      return b;
    }

    // GET: read all items and draw the table
    async function load() {
      const res = await fetch('/api/items');
      const items = await res.json();
      rows.replaceChildren();
      for (const item of items) {
        const tr = document.createElement('tr');
        for (const key of ['id', 'name', 'category', 'quantity', 'created_at']) {
          const td = document.createElement('td');
          td.textContent = item[key];      // textContent, never innerHTML: names can't inject HTML
          tr.append(td);
        }
        const td = document.createElement('td');
        td.append(button('Edit qty', () => update(item)), button('Delete', () => remove(item.id)));
        tr.append(td);
        rows.append(tr);
      }
    }

    // PUT: change the quantity of one item
    async function update(item) {
      const answer = prompt(`New quantity for "${item.name}"`, item.quantity);
      if (answer === null) return;
      const res = await fetch(`/api/items/${item.id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ quantity: Number(answer) }),
      });
      msg.textContent = res.ok ? '' : (await res.json()).error;
      load();
    }

    // DELETE: remove one item
    async function remove(id) {
      const res = await fetch(`/api/items/${id}`, { method: 'DELETE' });
      msg.textContent = res.ok ? '' : 'Delete failed';
      load();
    }

    // POST: add an item from the form
    document.getElementById('add').onsubmit = async (event) => {
      event.preventDefault();
      const form = new FormData(event.target);
      const res = await fetch('/api/items', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          name: form.get('name'),
          category: form.get('category'),
          quantity: Number(form.get('quantity')),
        }),
      });
      if (res.ok) {
        event.target.reset();
        msg.textContent = '';
      } else {
        msg.textContent = (await res.json()).error;
      }
      load();
    };

    document.getElementById('refresh').onclick = load;
    load();
  </script>
</body>
</html>
```

---

## 6. The phone remote (port 8080)

A separate nginx container serves a phone-friendly page on **port 8080** and forwards its `/api/`
calls to the Flask API. It adds two headers on the way through: the phone's address
(`X-Real-IP`) and `X-Source: phone`, so Grafana's **Top callers** panel can tell each phone apart
and separate phone traffic from the PC. The students type a name on the page, which tags their rows
too. The `limit_req` line is the DDoS protection — left off for now, turned on in Part C.

### 6.1 `phone/default.conf`

```bash
nano phone/default.conf
```

```nginx
# Phone page on port 8080. nginx serves the page and passes /api/ calls to the Flask API.
# Each phone's address goes to the API in X-Real-IP, so Grafana can tell the phones apart.

# DDoS protection (Part C): at most 5 requests per second from each address.
limit_req_zone $binary_remote_addr zone=perip:10m rate=5r/s;
limit_req_status 429;

server {
    listen 8080;
    root /usr/share/nginx/html;
    index index.html;

    location /api/ {
        # limit_req zone=perip burst=10 nodelay;     # Part C: remove the # to turn protection on
        proxy_pass http://api:5000;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Source  phone;
    }
}
```

### 6.2 `phone/html/index.html`

Four big buttons — GET, POST, PUT, DELETE. POST adds a random item; PUT and DELETE pick a real item
id first, so they always act on something. Every tap is one API call that shows on the dashboard.

```bash
nano phone/html/index.html
```

```html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Lab Remote</title>
  <style>
    * { box-sizing: border-box; }
    body { font-family: system-ui, sans-serif; margin: 0; padding: 1rem; background: #0f172a; color: #e2e8f0; }
    h1 { font-size: 1.3rem; margin: 0 0 .2rem; }
    .hint { color: #94a3b8; font-size: .85rem; margin-bottom: 1rem; }
    input { width: 100%; font: inherit; padding: .7rem; border-radius: .5rem; border: 0; margin-bottom: 1rem; }
    .grid { display: grid; grid-template-columns: 1fr 1fr; gap: .7rem; }
    button { font: inherit; font-weight: 700; font-size: 1.05rem; padding: 1.1rem .5rem; border: 0; border-radius: .7rem; color: #fff; }
    button:active { transform: scale(.97); }
    .get { background: #2563eb; } .post { background: #16a34a; }
    .put { background: #d97706; } .delete { background: #dc2626; }
    #last { font-family: ui-monospace, monospace; font-size: .85rem; color: #cbd5e1; margin-top: 1rem; min-height: 2.4rem; word-break: break-all; }
  </style>
</head>
<body>
  <h1>Lab Remote</h1>
  <div class="hint">Your name labels your requests in Grafana.</div>
  <input id="who" placeholder="Your name (e.g. Juan's phone)">

  <div class="grid">
    <button class="get"    onclick="call('GET',    '/api/items')">GET list</button>
    <button class="post"   onclick="addItem()">POST add</button>
    <button class="put"    onclick="editItem()">PUT update</button>
    <button class="delete" onclick="deleteItem()">DELETE</button>
  </div>

  <div id="last"></div>

  <script>
    const last = document.getElementById('last');
    const categories = ['network', 'compute', 'storage', 'other'];
    const rand = (list) => list[Math.floor(Math.random() * list.length)];

    // The name box tags every request so the instructor can see who sent what.
    function headers() {
      const name = document.getElementById('who').value.trim();
      const h = { 'Content-Type': 'application/json' };
      if (name) h['X-Client-Name'] = name;
      return h;
    }

    async function call(method, path, body) {
      const opts = { method, headers: headers() };
      if (body !== undefined) opts.body = JSON.stringify(body);
      try {
        const res = await fetch(path, opts);
        const text = await res.text();
        last.textContent = `${method} ${path} -> ${res.status}\n${text.slice(0, 200)}`;
        return { res, text };
      } catch (e) {
        last.textContent = `${method} ${path} -> failed: ${e}`;
      }
    }

    // Pick a random existing item id, so PUT and DELETE act on something real.
    async function anyId() {
      const res = await fetch('/api/items');
      const items = await res.json();
      return items.length ? rand(items).id : null;
    }

    function addItem() {
      call('POST', '/api/items', {
        name: 'Item ' + Math.floor(Math.random() * 1000),
        category: rand(categories),
        quantity: 1 + Math.floor(Math.random() * 9),
      });
    }

    async function editItem() {
      const id = await anyId();
      if (id === null) return addItem();
      call('PUT', `/api/items/${id}`, { quantity: Math.floor(Math.random() * 20) });
    }

    async function deleteItem() {
      const id = await anyId();
      if (id === null) { last.textContent = 'Nothing to delete — add one first.'; return; }
      call('DELETE', `/api/items/${id}`);
    }
  </script>
</body>
</html>
```

---

## 7. Start it and test the API

```bash
cd ~/inventory-lab
docker compose up -d --build
docker compose ps
```

`db` must show **healthy**, and `api`, `phone` and `grafana` **running**. If one keeps restarting,
`docker compose logs api` (or `phone`, `grafana`) shows why.

Test each method from the VM with `curl`:

```bash
# GET all items
curl -s localhost:5000/api/items

# POST a new item (prints the new item with its id)
curl -s -X POST localhost:5000/api/items \
  -H 'Content-Type: application/json' \
  -d '{"name":"Access point","category":"network","quantity":3}'

# PUT: change only the quantity of item 5 (use an id the GET showed)
curl -s -X PUT localhost:5000/api/items/5 \
  -H 'Content-Type: application/json' -d '{"quantity":9}'

# DELETE it (HTTP/1.1 204 = deleted, 404 = no such id)
curl -s -i -X DELETE localhost:5000/api/items/5 | head -1

# A bad POST is refused with 400
curl -s -X POST localhost:5000/api/items -H 'Content-Type: application/json' -d '{"name":""}'
```

The phone path (through nginx on 8080) works the same; the request is logged as `source=phone`:

```bash
curl -s localhost:8080/api/items -H 'X-Client-Name: test' | head -c 100
```

**Checkpoint 1:** `curl -s localhost:5000/api/items` prints the sample items as JSON, and each call
you just ran added a row to `requests`:

```bash
docker compose exec db psql -U lab -d inventory -c "SELECT method, path, status, source FROM requests ORDER BY id DESC LIMIT 5;"
```

---

## 8. Open it to the classroom (Wi-Fi)

Students and phones reach the app through the instructor machine's **Wi-Fi address**. Pick one way:

**A. VM on the instructor laptop, VMware port forwarding (recommended).** The VM keeps its NAT
adapter; the laptop forwards the ports from its Wi-Fi address. On the laptop: VMware → **Edit →
Virtual Network Editor → Change Settings → VMnet8 → NAT Settings… → Port Forwarding → Add**:

| Host port | Type | Virtual machine IP | VM port | For |
|---|---|---|---|---|
| `8080` | TCP | `<vm-nat-ip>` | `8080` | App + phone remote + load tests |
| `5432` | TCP | `<vm-nat-ip>` | `5432` | Students' Grafana (read-only) |
| `3100` | TCP | `<vm-nat-ip>` | `3000` | The projector Grafana (port 3000 is already used on the instructor laptop) |

`<vm-nat-ip>` is the VM's address from `ip -br a`. **OK → Apply → OK**.
Then `<instructor-ip>` = the laptop's Wi-Fi address: `ipconfig` → *Wireless LAN adapter Wi-Fi* →
IPv4 Address (e.g. `192.168.1.5`).

**B. VM bridged to the Wi-Fi.** VM → Settings → Network Adapter → **Bridged** to the Wi-Fi adapter.
The VM gets its own Wi-Fi address, which is `<instructor-ip>`. No forwarding needed, and Grafana
sees each caller's real address. Some Wi-Fi networks don't allow bridged VMs; if the VM gets no
address, use A.

**Check from one student PC before class** (PowerShell):

```powershell
Test-NetConnection <instructor-ip> -Port 8080     # TcpTestSucceeded : True
Test-NetConnection <instructor-ip> -Port 5432     # TcpTestSucceeded : True
```

and open `http://<instructor-ip>:8080` on a **phone** on the same Wi-Fi: the phone remote must load.

| Fails | Cause | Fix |
|---|---|---|
| Both ports fail from every PC, but work on the instructor machine itself | The Wi-Fi blocks devices from reaching each other (client isolation) | Use a Wi-Fi without isolation (your own router or a hotspot) for everyone |
| Both fail | Wrong address, VMware forwarding missing, or a firewall on the instructor machine | `ipconfig` again; check the forwarding rules; allow 8080 and 5432 |
| 8080 works, 5432 doesn't | The `5432:5432` line is missing in `docker-compose.yml`, or no forward for 5432 | Add it, `docker compose up -d` |

> **With A, every request reaches the app from the same address** (VMware's NAT). The per-address
> rate limit in Part C then counts the **whole class as one caller**: once it's on, everyone shares
> 5 requests/second, phones included. That's still a good demo (talk about legitimate users caught
> by a blunt limit), and the dashboards still tell callers apart by the **name** they type. With B,
> each caller keeps its own address and its own limit.

## 9. The projector dashboard and the phones

### 9.1 Sign in and open the dashboard

1. On the projector PC, open **`http://<instructor-ip>:3100`** (way A in step 8) or **`http://<instructor-ip>:3000`** (way B).
2. Sign in as **`admin`** / **`C1sc0123`**.
3. Open **Dashboards → Lab → Lab Inventory**.

Check the data source: **Connections → Data sources → Inventory DB → Save & test** must say
*Database Connection OK*.

### 9.2 Watch the UI change the dashboard

Put two windows side by side — the UI at `http://<vm-nat-ip>:5000` (from the instructor laptop) and the dashboard:

1. **Add** `Firewall`, `network`, `5`. Within 5 s **Items** +1, **Total quantity** +5, the *network*
   bar grows, the row appears, and the **Requests per second** / **Top callers** panels tick.
2. **Edit qty** on a row (PUT) and **Delete** one. The numbers follow.

### 9.3 Bring in the phones

Phones must be on a network that reaches the lab machine (see *You need* at the top).
On each phone, open **`http://<instructor-ip>:8080`**, type a name, and tap
the buttons. Each tap is a GET / POST / PUT / DELETE that shows on the dashboard within 5 seconds,
and the phone's name appears in **Top callers**.

> **Talk point:** the phones never touch the database directly. They hit nginx on 8080, which
> forwards to the API, which does the SQL. Three layers — exactly like a real web app behind a
> reverse proxy.

### 9.4 Build a panel by hand

1. On **Lab Inventory**, click **Edit → Add → Visualization**, data source **Inventory DB**.
2. Switch the query from **Builder** to **Code** and type:

   ```sql
   SELECT category, count(*) AS items
   FROM items GROUP BY category ORDER BY category
   ```

3. Set **Format** to **Table**, **Run query**, then change the visualization (top right) to
   **Pie chart**. Title it `Items per category`, **Save dashboard**.

**Checkpoint 2:** every Add / Update / Delete from a PC or a phone shows on the dashboard within 5 s,
and each phone shows up by name in **Top callers**.

---

## 10. The instructor's load-test script: `loadtest.sh`

For testing the target yourself before class (from the instructor machine). Students use Apache
Bench directly in Part C.

```bash
nano loadtest.sh
```

```bash
#!/usr/bin/env bash
# Classroom load test: send a burst of GET requests to the lab's own API so the
# traffic shows up in Grafana. Run it on the VM against localhost, or from one PC
# against the instructor VM. This is a teaching tool for the rate-limit lab; point
# it only at your own lab VM.
#
#   bash loadtest.sh [url] [total_requests] [concurrency]
#   bash loadtest.sh http://192.168.1.50:8080/api/items 2000 50
set -euo pipefail

URL="${1:-http://localhost:8080/api/items}"
TOTAL="${2:-2000}"
CONCURRENCY="${3:-50}"

echo "Load test -> $URL"
echo "  $TOTAL requests, $CONCURRENCY at a time"
echo

if command -v ab >/dev/null 2>&1; then
  # Apache Bench: -H tags the rows in Grafana as coming from the load test.
  ab -n "$TOTAL" -c "$CONCURRENCY" -H "X-Client-Name: loadtest" "$URL"
else
  echo "ab not found (sudo apt-get install -y apache2-utils). Using a curl fallback."
  start=$(date +%s)
  done=0
  while [ "$done" -lt "$TOTAL" ]; do
    for _ in $(seq 1 "$CONCURRENCY"); do
      curl -s -o /dev/null -H "X-Client-Name: loadtest" "$URL" &
    done
    wait
    done=$((done + CONCURRENCY))
    printf "\r  sent %d/%d" "$done" "$TOTAL"
  done
  echo
  echo "  took $(( $(date +%s) - start ))s"
fi
echo
echo "Watch Grafana: 'Requests per second by method' spikes, 'Response time' climbs."
echo "With the rate limit on (phone/default.conf, Part C), 'Rejected (429)' rises instead."
```

Install Apache Bench once (optional — the script falls back to `curl` without it):

```bash
sudo apt-get install -y apache2-utils
```

Test it once on the instructor machine: `bash loadtest.sh http://localhost:8080/api/items 2000 50`.
The projector dashboard must spike.

---

# Part B. Students: build your own Grafana on the instructor's database

Each student runs Grafana on **their own** machine and connects it to the **instructor's** database.
You only read it, with a read-only login, so nothing you do in Grafana can change the instructor's
data. Every request anyone sends to the app shows up on your dashboard.

You need the instructor's address, `<instructor-ip>`, from the board.

## B1. Start Grafana

On your **VM** (the Rivan VM is fine: Grafana runs as its own container and doesn't touch the
console):

```bash
docker run -d --name grafana --restart unless-stopped -p 3000:3000 \
  -e GF_SECURITY_ADMIN_PASSWORD=C1sc0123 grafana/grafana:11.3.0
docker ps --filter name=grafana        # STATUS: Up
```

Check that your VM reaches the instructor's database:

```bash
timeout 3 bash -c "</dev/tcp/<instructor-ip>/5432" && echo "5432 reachable"
```

On your PC, open **`http://<your-vm-nat-ip>:3000`** (the `ens34` address from `ip -br a`) and sign
in as **`admin`** / **`C1sc0123`**.

> No VM? Grafana for Windows works too: download the Windows zip from grafana.com, run
> `bin\grafana-server.exe`, open `http://localhost:3000` (`admin` / `admin`).

## B2. Connect to the instructor's database

**Connections → Data sources → Add data source → PostgreSQL**:

| Field | Value |
|---|---|
| Name | `Instructor DB` |
| Host URL | `<instructor-ip>:5432` |
| Database name | `inventory` |
| Username | `grafana_ro` |
| Password | `readonly` |
| TLS/SSL Mode | `disable` |
| Version | `15+` |

**Save & test** must say *Database Connection OK*.

## B3. Build the dashboard by hand

**Dashboards → New → New dashboard → Add visualization → Instructor DB**. For each panel below: in
the query editor switch **Builder → Code**, paste the SQL, set **Format**, **Run query**, choose the
visualization (top right), type the title, then **Back to dashboard**.

| # | Title | Visualization | Format | SQL |
|---|---|---|---|---|
| 1 | Requests / sec (last 1 min) | Stat (unit: *requests/sec*) | Table | `SELECT count(*)::float / 60 AS rps FROM requests WHERE ts > now() - interval '1 minute'` |
| 2 | Rejected (429) last 1 min | Stat | Table | `SELECT count(*) AS rejected FROM requests WHERE status = 429 AND ts > now() - interval '1 minute'` |
| 3 | Requests per second by method | Time series | Time series | `SELECT date_trunc('second', ts) AS time, method AS metric, count(*) AS value FROM requests WHERE $__timeFilter(ts) GROUP BY 1, 2 ORDER BY 1` |
| 4 | Response time (ms) | Time series | Time series | `SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'avg' AS metric, avg(duration_ms) AS value FROM requests WHERE $__timeFilter(ts) GROUP BY 1 ORDER BY 1` |
| 5 | Top callers (last 5 min) | Table | Table | `SELECT COALESCE(NULLIF(client_name, ''), client_ip) AS caller, count(*) AS requests, sum((status >= 400)::int) AS errors FROM requests WHERE ts > now() - interval '5 minutes' GROUP BY 1 ORDER BY requests DESC LIMIT 15` |
| 6 | Stock by category | Bar chart | Table | `SELECT category, sum(quantity) AS quantity FROM items GROUP BY category ORDER BY category` |

Then, at the top right: time range **Last 15 minutes**, refresh **5s**. **Save dashboard** as
`DDoS watch - <your name>`.

> `$__timeFilter(ts)` is a Grafana macro: Grafana replaces it with the time range at the top right.
> Panel 4 can also show the 95th percentile: add a second query
> `SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'p95' AS metric, percentile_cont(0.95) WITHIN GROUP (ORDER BY duration_ms) AS value FROM requests WHERE $__timeFilter(ts) GROUP BY 1 ORDER BY 1`.

> **Ask:** "Why does panel 1 use `count(*)` and panel 6 `sum(quantity)`?" One counts requests (rows
> in the log), the other adds up stock. Same database, different questions.

**Checkpoint B:** your six panels show data, and the numbers match the projector.

---

# Part C. Together: normal traffic, the flood, the defence

Everyone keeps their own dashboard open. The instructor's dashboard is on the projector.

## C1. Normal traffic (phones)

Everyone opens **`http://<instructor-ip>:8080`** on their phone (same Wi-Fi), types a name, and taps
GET / POST / PUT / DELETE. Within 5 seconds every dashboard shows the taps, and **Top callers** lists
the names.

## C2. The flood (protection off)

On your **VM**, install Apache Bench once and flood the instructor's app:

```bash
sudo apt-get install -y apache2-utils
ab -n 3000 -c 60 -H "X-Client-Name: $(hostname)" http://<instructor-ip>:8080/api/items
```

`-n 3000` sends 3000 requests, `-c 60` 60 at a time. On every dashboard:

- **Requests / sec** turns red,
- **Requests per second by method** spikes on `GET`,
- **Response time** climbs: the app handles 32 requests at once and the rest wait,
- **Top callers** shows each student's VM name (`rivan-1`, `rivan-2`, …),
- **Rejected (429)** stays 0: nothing stops the flood yet.

Phones feel the app slow down.

> **Talk point:** this is the same tool you'd use to measure how much traffic a server can take. A
> denial-of-service attack is this, from many sources at once, against a server without permission.
> Here it's the class's own lab app, so it's a measurement.

## C3. The defence (instructor turns on the rate limit)

On the instructor machine:

```bash
cd ~/inventory-lab
nano phone/default.conf          # remove the # in front of:  limit_req zone=perip burst=10 nodelay;
docker compose restart phone
```

Everyone runs the same `ab` command again. On every dashboard:

- **Rejected (429)** climbs,
- **Response time** stays flat: the app only gets what passes the limit,
- `ab` reports many *Non-2xx responses*: those are the 429s.

> **Ask:** "The flood still arrives. What changed?" nginx answers the excess itself with a cheap
> `429` and never passes it to the app and the database. Real DDoS protection (CDNs, WAFs, cloud
> load balancers) does the same further out, closer to the attacker.

> With the instructor VM behind VMware port forwarding (step 8, way A), the whole class shares one
> limit, so phones get 429s too while the flood runs. Use it: a blunt limit also blocks
> legitimate users, which is why real systems limit per user or per API key.

**Checkpoint C:** with protection off the flood drives response time up and 429s stay 0; with it
on, 429s rise and response time stays flat. Every student saw both on their own dashboard.

## C4. Reset

Instructor, to clear the traffic log for the next class (stock stays):

```bash
docker compose exec db psql -U lab -d inventory -c "TRUNCATE requests;"
```

Turn protection off again: put the `#` back in `phone/default.conf`, `docker compose restart phone`.

Students can remove their Grafana with `docker rm -f grafana`.

Only aim the load test at the instructor's lab app, never at any other machine or service.

---

## Daily use

| Task | Command (in `~/inventory-lab`) |
|---|---|
| Stop everything, keep the data | `docker compose down` |
| Start again | `docker compose up -d` |
| Rebuild after editing `app.py` or the PC UI | `docker compose up -d --build api` |
| Reload the phone page or `default.conf` | `docker compose restart phone` |
| Reload Grafana after editing a provisioning file | `docker compose restart grafana` |
| Open the database shell | `docker compose exec db psql -U lab -d inventory` |
| Clear the traffic log (clean demo) | `docker compose exec db psql -U lab -d inventory -c "TRUNCATE requests;"` |
| Delete everything, data included (re-runs `init.sql`) | `docker compose down -v` |

## Checklist

| # | Who | Check | How |
|---|---|---|---|
| 1 | Instructor | All four services up | `docker compose ps`: `db` healthy, `api`/`phone`/`grafana` running |
| 2 | Instructor | API answers and logs | `curl -s localhost:5000/api/items`; a new row in `requests` |
| 3 | Instructor | Read-only login exists | `docker compose exec db psql -U grafana_ro -d inventory -c "SELECT count(*) FROM requests;"` works |
| 4 | Instructor | Reachable from the Wi-Fi | From a student PC: `Test-NetConnection <instructor-ip> -Port 8080` and `-Port 5432` succeed |
| 5 | Instructor | Phones reach it | `http://<instructor-ip>:8080` opens on a phone |
| 6 | Instructor | Projector dashboard | *Lab Inventory* follows the phones within 5 s |
| 7 | Student | Grafana up | `http://<your-vm-nat-ip>:3000` opens |
| 8 | Student | Data source | *Instructor DB* → **Save & test**: *Database Connection OK* |
| 9 | Student | Six panels | Numbers match the projector |
| 10 | Everyone | Flood visible | `ab …` → requests/sec and response time climb on every dashboard |
| 11 | Everyone | Defence visible | rate limit on → 429s rise, response time flat on every dashboard |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `docker compose up` stops at *pull access denied* or *timeout* | No internet on the VM | `ping -c 3 google.com`; fix the machine's network (`ip route` must show a default route) |
| *port is already allocated* | Port 3000, 5000 or 8080 in use | `docker ps` to find it, or change the left port in `docker-compose.yml` |
| Browser/phone can't open `:5000`/`:8080`/`:3000`, but `curl localhost` works on the VM | Wrong address, or the device can't reach the VM | Use the machine's own address (`ip -br a`). Phones must be on a network that reaches it; a VM behind VMware NAT isn't reachable from phones, so bridge it instead |
| Phone page loads but buttons show *failed* | nginx can't reach the API | `docker compose logs phone`; check `proxy_pass http://api:5000` and that `api` is running |
| `api` keeps restarting | A typo in `app.py` | `docker compose logs api` shows the Python error and line |
| UI shows nothing, `/api/items` returns 500 | Tables missing: `init.sql` only runs on an empty volume | Fix `db/init.sql`, then `docker compose down -v && docker compose up -d` (deletes data) |
| Grafana panels say *No data* | Data source can't reach the DB, or time range too narrow | Inventory DB → **Save & test**; set range to **Last 15 minutes**; `docker compose restart grafana` |
| Traffic panels empty but stock panels work | No requests logged yet | Click around the UI/phone, or run `loadtest.sh`; check `SELECT count(*) FROM requests;` |
| Dashboard **Lab Inventory** isn't there | JSON error in `inventory.json` | `docker compose logs grafana \| grep -i dashboard` |
| 429s never appear in Part C3 | `limit_req` still commented, or phone not restarted | Remove the `#`, then `docker compose restart phone` |
| Flood barely moves the graphs | Too few requests, or `ab` not installed (slow curl fallback) | `sudo apt-get install -y apache2-utils`; raise the numbers: `bash loadtest.sh <url> 5000 100` |
| Grafana login fails with `C1sc0123` | The `grafana-data` volume kept an old password | `docker compose exec grafana grafana cli admin reset-admin-password C1sc0123` |
| Student: *Save & test* fails, `connection refused` / timeout | The VM can't reach `<instructor-ip>:5432` | `timeout 3 bash -c "</dev/tcp/<instructor-ip>/5432"` on the VM; check step 8 (forwarding, firewall, Wi-Fi isolation) |
| Student: *password authentication failed for user "grafana_ro"* | The login wasn't created (the database volume existed before) | Instructor: the one-line `CREATE ROLE grafana_ro …` in step 3.2 |
| Student: *permission denied for table …* | A query touches a table other than `items` / `requests` | Use only the queries from B3 |
| Student: panels empty but *Save & test* works | Time range or refresh | **Last 15 minutes**, refresh **5s**; send a few phone taps |
| Student: `ab: command not found` | Apache Bench not installed | `sudo apt-get install -y apache2-utils` |
| Student: `ab` says *apr_socket_recv: Connection reset* | Too many connections for the Wi-Fi | Lower it: `-c 20` |
| Student dashboards don't match the projector | Different time range | Same range on both: **Last 15 minutes** |
