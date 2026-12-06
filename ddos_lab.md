# DDoS lab: your own Wi-Fi, a phone remote, pings and a flood on your own Grafana

> **A separate lab.** It isn't part of the Rivan Console setup and doesn't run on the Rivan Console
> VM. Each student uses a second VM, **`DDoS-Lab-m`** at **`10.m.1.150`**, and their own
> **Access Point**.

Every student builds the whole lab on their own VM: a small inventory app, its database, a phone
page, a **ping logger** and **Grafana**. Their Access Point makes a Wi-Fi network. Phones join it,
open the phone remote, tap **GET / POST / PUT / DELETE** and **ping** the VM, and every tap and
ping shows up on that student's Grafana within 5 seconds. Then the student floods the app, watches
the dashboard react, and turns on the defences.

```
            Classroom switch (lab LAN, 10.m.1.x)
               │                              │
         PC m (wired)                 Access Point m: WAN port 10.m.1.200
               │                              │
           VMware                             │ Wi-Fi "Rivan-Lab-m" (192.168.x.x, from the AP)
             DDoS-Lab-m VM                    │
               ens33 Bridged 10.m.1.150 ◀─────┴── phones: HTTP :8080 (taps), ping
               ens34 NAT     internet (installs only)
               Docker: db · api · phone (nginx :8080) · pinglog · grafana :3000
```

**How a tap or a ping reaches Grafana:**

| Phone does | Goes to | Becomes |
|---|---|---|
| Taps GET / POST / PUT / DELETE on the phone remote | nginx :8080 → Flask API → PostgreSQL | one row in `requests` (method, status, time, caller) |
| Pings `10.m.1.150` | the VM itself; the **ping logger** sees it | one row in `requests` with method **PING** |
| (Grafana) | reads `requests` and `items` every 5 seconds | the panels move |

> **Why the Access Point's WAN port, not a LAN port.** Every student's AP hands out addresses
> (DHCP) on its own Wi-Fi. If its **LAN** port were in the shared switch, twelve APs would hand out
> addresses on the same wire and fight. With the **WAN / Internet** port in the switch, each AP's
> Wi-Fi stays its own small network, and phones reach the VM through the AP.

> Because phones go through the AP, the VM sees all of them coming from the AP's address
> (`10.m.1.200`). The phone remote asks each phone for a **name**, so Grafana's *Top callers* still
> tells them apart. Pings have no name: they show as `10.m.1.200`.

**Time:** about 30 minutes for the AP and the VM, 60 minutes to build the lab, 20 minutes for the
demo.

---

## At a glance

| Item | Value (PC number `m`) | PC 1 |
|---|---|---|
| Lab VM | `DDoS-Lab-m`, user `rivan`, password `C1sc0123` | `DDoS-Lab-1` |
| VM address on the lab LAN (`ens33`) | `10.m.1.150` | `10.1.1.150` |
| Access Point WAN address | `10.m.1.200` | `10.1.1.200` |
| Access Point Wi-Fi | `Rivan-Lab-m`, a password you choose | `Rivan-Lab-1` |
| Phone remote (from phones) | `http://10.m.1.150:8080` | `http://10.1.1.150:8080` |
| Grafana (from phones) | `http://10.m.1.150:3000`, `admin` / `C1sc0123` | |
| From the student's own PC | the VM's **NAT address** (`ens34`): `http://<nat-ip>:3000`, `:5000`, `:8080` | |
| Project folder | `~/inventory-lab` | |
| Database | PostgreSQL 16, `inventory`, user `lab` / `labpass`, only reachable on the VM | |

The PC's own browser can't open `10.m.1.150` (Windows has no address on the lab LAN), so on the PC
use the VM's NAT address. Phones use `10.m.1.150`.

---

# Part A. The Access Point and the VM

## A1. Set up the Access Point (once per student)

Any home Wi-Fi router works. Its admin page is usually `http://192.168.0.1` or `http://192.168.1.1`
(printed on its label). Connect to it first with its default Wi-Fi or a cable to a **LAN** port.

| Setting | Value |
|---|---|
| Operation mode | **Router** (not *Access Point / Bridge* mode) |
| **WAN / Internet** connection type | **Static IP** |
| WAN IP address | `10.m.1.200` |
| Subnet mask | `255.255.255.0` |
| Default gateway | `10.m.1.4` (or leave empty if it allows) |
| DNS | `8.8.8.8` |
| Wi-Fi name (SSID) | `Rivan-Lab-m` |
| Wi-Fi security | WPA2, a password you write on the board |
| LAN DHCP server | **On** (the default; phones get `192.168.x.x` addresses from it) |

Save, then plug a cable from the AP's **WAN / Internet** port (often a different colour) into a
port on the **classroom switch**. Never plug its LAN ports into the switch.

The AP has no internet. That's expected: phones may show *No internet* or *Connected, without
internet* on this Wi-Fi. Tell them to **stay connected** anyway (on Android, tap *Keep Wi-Fi
connection*; switch off mobile data during the lab so the phone doesn't jump back to it).

## A2. Set up the VM `DDoS-Lab-m`

**ISO:** `ubuntu-24.04.5-live-server-amd64.iso` (Ubuntu Server 24.04.5 LTS, 64-bit PC, 3.8 GB). On the
instructor laptop it's at `D:\__RivanVMs\CloudPlus\ubuntu-24.04.5-live-server-amd64.iso`.
Elsewhere, download it from https://releases.ubuntu.com/24.04.5/ (the **live-server-amd64** file).
Use the **Server** image, not Desktop, and not 26.04.

**VMware:** VMnet0 must be bridged to the PC's **wired** adapter (Edit → Virtual Network Editor →
Change Settings → VMnet0 → Bridged to: the wired Ethernet adapter, not *Automatic*). The Rivan
Console VM already needs this, so it's usually done.

**Create the VM:** VMware → **File → New Virtual Machine → Typical** → the ISO → name `DDoS-Lab-m`
→ disk **30 GB** → **Customize Hardware**:

| Setting | Value |
|---|---|
| Memory | **4 GB** (2 GB minimum) |
| Processors | **2** or more |
| Network Adapter | **Bridged**, *Replicate physical network connection state* unticked |
| **Add… → Network Adapter** (Network Adapter 2) | **NAT**, *Connect at power on* |

**Install Ubuntu:**

| Screen | Choose |
|---|---|
| Language / keyboard | English, English (US), *Continue without updating* |
| Network | Two adapters. The one with *autoconfiguration failed* (`ens33`) → **Edit IPv4 → Manual**: Subnet `10.m.1.0/24`, Address `10.m.1.150`, Gateway **empty**, Name servers `8.8.8.8,1.1.1.1`. Leave the DHCP one (`ens34`, NAT) as it is |
| Proxy / mirror | empty; wait for the mirror test to pass |
| Storage | Use an entire disk, **untick** *Set up this disk as an LVM group* |
| Profile | name `Rivan`, server `ddos-lab-m`, user `rivan`, password `C1sc0123` |
| Ubuntu Pro | Skip for now |
| SSH | tick **Install OpenSSH server** |
| Snaps | none (not *docker*) |

**Reboot Now** and log in as `rivan`. Check:

```bash
ip -br a              # ens33 10.m.1.150/24, ens34 a NAT address (write it down: <nat-ip>)
ping -c 2 8.8.8.8     # internet, through the NAT adapter
ping -c 2 10.m.1.200  # your Access Point, through the switch
```

**Install Docker:**

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER
exit                                 # log out and back in so "docker" works without sudo
docker --version && docker compose version
```

From here on you can work from SecureCRT on the PC: `ssh rivan@<nat-ip>`.

| Check fails | Fix |
|---|---|
| `ens33` has no `10.m.1.150` | The IP was typed on the wrong adapter: `sudo nano /etc/netplan/50-cloud-init.yaml`, put `10.m.1.150/24` under the adapter that isn't DHCP, `sudo netplan apply` |
| `ens33` is DOWN | VM → Settings → Network Adapter: **Connected**, *Replicate…* unticked; VMnet0 bridged to the wired adapter; PC cable in the switch |
| `8.8.8.8` fails | Network Adapter 2 must be **NAT** and connected; the PC must have internet |
| `10.m.1.200` fails | The AP's WAN port isn't in the switch, or its WAN IP isn't `10.m.1.200` |

> Before you zip or copy this VM, untick **VM → Settings → CD/DVD → Connected** and **Connect at
> power on**, so the copy doesn't look for the ISO on another PC.

---

# Part B. Build the lab (on the VM)

## 1. Check the VM

```bash
ping -c 3 google.com        # internet, needed to download the images
docker --version
docker compose version
sudo ss -tlnp | grep -E ':(3000|5000|5432|8080) '     # no output = all four ports are free
```

| Result | Fix |
|---|---|
| `ping` fails | Fix the VM's network first (A2) |
| `docker: command not found` | Install Docker (A2) |
| `permission denied ... docker.sock` | `exit` and log in again, so the docker group applies |
| A line for port 3000, 5000, 5432 or 8080 | Something already uses it. `docker ps` shows what. Stop it, or change the **left** port number in step 3 |

## 2. Create the project folder

```bash
mkdir -p ~/inventory-lab/{db,app/static,phone/html,pinglog,grafana/provisioning/datasources,grafana/provisioning/dashboards,grafana/dashboards}
cd ~/inventory-lab
```

At the end of step 7 the folder holds these files:

```
inventory-lab/
├── docker-compose.yml                              runs db, api, phone, pinglog, grafana
├── loadtest.sh                                     the HTTP flood (step 10)
├── db/init.sql                                     items + requests tables
├── app/
│   ├── Dockerfile                                  builds the API image
│   ├── requirements.txt                            Python packages
│   ├── app.py                                      GET / POST / PUT / DELETE + request log
│   └── static/index.html                           the PC web UI
├── phone/
│   ├── default.conf                                nginx :8080, forwards /api/ to the API
│   └── html/index.html                             the phone remote
├── pinglog/
│   ├── Dockerfile                                  builds the ping logger
│   └── pinglog.py                                  writes every ping into the requests table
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
      - "127.0.0.1:5432:5432"   # only this VM: the ping logger writes here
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

  # Ping logger: every ping this VM receives becomes a row in "requests" (method PING).
  # It needs the VM's own network to see the pings, and NET_RAW to read them.
  pinglog:
    build: ./pinglog
    network_mode: host
    cap_add:
      - NET_RAW
    environment:
      DATABASE_URL: postgresql://lab:labpass@127.0.0.1:5432/inventory
    depends_on:
      db:
        condition: service_healthy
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

The database is published on `127.0.0.1` only: the ping logger, which runs on the VM's own network,
writes to it there, and nothing outside the VM can reach it. Phones use nginx on **8080**; Grafana
is on **3000**; the API's port 5000 is for testing.

### 3.2 `db/init.sql`

PostgreSQL runs this once, the first time the `dbdata` volume is empty. It creates **two** tables:
`items` (the stock) and `requests` (one row per API call or ping: the traffic the dashboard graphs).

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

Nine panels, refreshed every 5 seconds. The top row are the numbers to watch during the flood
(requests/sec, rejected 429s); the middle row is the live traffic, where pings show as their own
**PING** line; the bottom is the stock. Step 9.4 shows how to build a panel by hand.

```bash
nano grafana/dashboards/inventory.json
```

```json
{
  "uid": "lab-inventory",
  "title": "Lab Inventory",
  "refresh": "5s",
  "time": {
    "from": "now-15m",
    "to": "now"
  },
  "schemaVersion": 39,
  "panels": [
    {
      "id": 1,
      "type": "stat",
      "title": "Items",
      "gridPos": {
        "x": 0,
        "y": 0,
        "w": 6,
        "h": 5
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 6,
        "y": 0,
        "w": 6,
        "h": 5
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 12,
        "y": 0,
        "w": 6,
        "h": 5
      },
      "fieldConfig": {
        "defaults": {
          "unit": "reqps",
          "thresholds": {
            "steps": [
              {
                "color": "green",
                "value": null
              },
              {
                "color": "orange",
                "value": 20
              },
              {
                "color": "red",
                "value": 50
              }
            ]
          }
        }
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 18,
        "y": 0,
        "w": 6,
        "h": 5
      },
      "fieldConfig": {
        "defaults": {
          "thresholds": {
            "steps": [
              {
                "color": "green",
                "value": null
              },
              {
                "color": "red",
                "value": 1
              }
            ]
          }
        }
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 0,
        "y": 5,
        "w": 12,
        "h": 9
      },
      "fieldConfig": {
        "defaults": {
          "unit": "reqps",
          "custom": {
            "drawStyle": "line",
            "fillOpacity": 20,
            "stacking": {
              "mode": "normal"
            }
          }
        }
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 12,
        "y": 5,
        "w": 12,
        "h": 9
      },
      "fieldConfig": {
        "defaults": {
          "unit": "ms",
          "custom": {
            "drawStyle": "line",
            "fillOpacity": 10
          }
        }
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
          "editorMode": "code",
          "format": "time_series",
          "rawQuery": true,
          "rawSql": "SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'avg' AS metric, avg(duration_ms) AS value FROM requests WHERE $__timeFilter(ts) AND method <> 'PING' GROUP BY 1 UNION ALL SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'p95' AS metric, percentile_cont(0.95) WITHIN GROUP (ORDER BY duration_ms) AS value FROM requests WHERE $__timeFilter(ts) AND method <> 'PING' GROUP BY 1 ORDER BY 1"
        }
      ]
    },
    {
      "id": 7,
      "type": "barchart",
      "title": "Quantity by category",
      "gridPos": {
        "x": 0,
        "y": 14,
        "w": 12,
        "h": 8
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 12,
        "y": 14,
        "w": 12,
        "h": 8
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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
      "gridPos": {
        "x": 0,
        "y": 22,
        "w": 24,
        "h": 9
      },
      "datasource": {
        "type": "grafana-postgresql-datasource",
        "uid": "inventory-db"
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "grafana-postgresql-datasource",
            "uid": "inventory-db"
          },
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

> `$__timeFilter(ts)` is a Grafana macro: Grafana replaces it with the time range at the top right.
> The response-time panel leaves out `PING` rows: a ping has no response time to measure.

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

Gunicorn runs the app with a fixed number of workers. During a flood the extra requests wait in
line, and that queue is what you see as rising response time in Grafana.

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
dashboard sees all traffic. `PUT` updates one item; send only the fields you want to change.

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

nginx serves a phone-friendly page on **port 8080** and forwards its `/api/` calls to the Flask
API, adding the caller's address (`X-Real-IP`) and `X-Source: phone`. Phones type a name on the
page, which tags their rows in Grafana. The `limit_req` line is the HTTP defence, off for now and
turned on in Part C.

### 6.1 `phone/default.conf`

```bash
nano phone/default.conf
```

```nginx
# Phone page on port 8080. nginx serves the page and passes /api/ calls to the Flask API.
# Each phone's address goes to the API in X-Real-IP, so Grafana can tell the phones apart.

# DDoS protection (step 9): at most 5 requests per second from each address.
limit_req_zone $binary_remote_addr zone=perip:10m rate=5r/s;
limit_req_status 429;

server {
    listen 8080;
    root /usr/share/nginx/html;
    index index.html;

    location /api/ {
        # limit_req zone=perip burst=10 nodelay;     # step 9: remove the # to turn protection on
        proxy_pass http://api:5000;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Source  phone;
    }
}
```

### 6.2 `phone/html/index.html`

Four big buttons: GET, POST, PUT, DELETE. POST adds a random item; PUT and DELETE pick a real item
first, so they always act on something. Every tap is one API call that shows on the dashboard.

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

## 7. The ping logger

A ping never reaches the app, so without this it would never show in Grafana. The ping logger
listens on the VM's network for **ICMP echo requests** (pings) and writes one row per ping into the
same `requests` table, with method **PING**. The VM still answers every ping as usual. During a
ping flood it writes at most 2,000 rows a second, so the database keeps up.

### 7.1 `pinglog/pinglog.py`

```bash
nano pinglog/pinglog.py
```

```python
"""Ping logger: every ping (ICMP echo request) this machine receives becomes one row
in the requests table, so pings show on the Grafana dashboard next to GET/POST/PUT/DELETE.

It listens on a raw ICMP socket, which gets a copy of every incoming ICMP packet;
the kernel still answers the pings as usual. Rows are written once a second in a batch.
"""
import os
import socket
import time

DATABASE_URL = os.environ.get("DATABASE_URL", "postgresql://lab:labpass@127.0.0.1:5432/inventory")
MAX_ROWS_PER_SECOND = int(os.environ.get("MAX_ROWS_PER_SECOND", "2000"))  # protects the database during a ping flood


def echo_request_source(packet: bytes):
    """Return the sender's address if the packet is an ICMP echo request (a ping), else None."""
    if len(packet) < 20:
        return None
    header_len = (packet[0] & 0x0F) * 4
    if len(packet) <= header_len or packet[header_len] != 8:  # ICMP type 8 = echo request
        return None
    return socket.inet_ntoa(packet[12:16])


def rows_for(sources):
    """One requests row per ping: method PING, status 0, no response time."""
    return [("PING", "/icmp", 0, src, "", "ping", 0) for src in sources]


def run(write, sock=None, clock=time.monotonic, once=False):
    sock = sock or socket.socket(socket.AF_INET, socket.SOCK_RAW, socket.IPPROTO_ICMP)
    sock.settimeout(0.5)
    pending, last_flush = [], clock()
    while True:
        try:
            packet, _ = sock.recvfrom(65535)
            src = echo_request_source(packet)
            if src and len(pending) < MAX_ROWS_PER_SECOND:
                pending.append(src)
        except socket.timeout:
            pass
        if clock() - last_flush >= 1.0:
            if pending:
                write(rows_for(pending))
                pending = []
            last_flush = clock()
            if once:
                return


def postgres_writer():
    import psycopg

    conn = None

    def write(rows):
        nonlocal conn
        try:
            if conn is None or conn.closed:
                conn = psycopg.connect(DATABASE_URL, autocommit=True)
            with conn.cursor() as cur:
                cur.executemany(
                    "INSERT INTO requests (method, path, status, client_ip, client_name, source, duration_ms) "
                    "VALUES (%s, %s, %s, %s, %s, %s, %s)",
                    rows,
                )
        except Exception as e:  # database restarting: drop this batch, try again next second
            print("pinglog: write failed:", e, flush=True)
            conn = None

    return write


if __name__ == "__main__":
    print("pinglog: logging pings to", DATABASE_URL.split("@")[-1], flush=True)
    run(postgres_writer())
```

### 7.2 `pinglog/Dockerfile`

```bash
nano pinglog/Dockerfile
```

```dockerfile
FROM python:3.12-slim
RUN pip install --no-cache-dir "psycopg[binary]==3.2.3"
COPY pinglog.py /pinglog.py
CMD ["python", "-u", "/pinglog.py"]
```

> **Ask:** "Why does this container use `network_mode: host`?" A container normally has its own
> network, so it would only see pings sent to the container. On the host's network it sees every
> ping that reaches the VM. `NET_RAW` is the one permission it needs to read raw packets.

---

## 8. Start it and test it

```bash
cd ~/inventory-lab
docker compose up -d --build
docker compose ps
```

`db` must show **healthy**; `api`, `phone`, `pinglog` and `grafana` **running**. If one keeps
restarting, `docker compose logs <name>` shows why.

Test each method with `curl`:

```bash
curl -s localhost:5000/api/items                                  # GET all items
curl -s -X POST localhost:5000/api/items \
  -H 'Content-Type: application/json' \
  -d '{"name":"Access point","category":"network","quantity":3}'  # POST (prints the new id)
curl -s -X PUT localhost:5000/api/items/5 \
  -H 'Content-Type: application/json' -d '{"quantity":9}'          # PUT: only the quantity
curl -s -i -X DELETE localhost:5000/api/items/5 | head -1         # DELETE: 204 = deleted
curl -s localhost:8080/api/items -H 'X-Client-Name: test' | head -c 100   # through the phone page
```

Test the ping logger:

```bash
ping -c 5 10.m.1.150
docker compose exec db psql -U lab -d inventory -c "SELECT method, client_ip, count(*) FROM requests GROUP BY 1, 2 ORDER BY 1;"
```

**Checkpoint 1:** the list shows your `GET`/`POST`/`PUT`/`DELETE` calls **and** `PING` rows.

---

## 9. Grafana and the phones

### 9.1 Sign in and open the dashboard

1. On the PC, open **`http://<nat-ip>:3000`** (phones: `http://10.m.1.150:3000`).
2. Sign in as **`admin`** / **`C1sc0123`**.
3. Open **Dashboards → Lab → Lab Inventory**.

Check the data source: **Connections → Data sources → Inventory DB → Save & test** must say
*Database Connection OK*.

### 9.2 Watch the PC UI change the dashboard

Put two windows side by side: the UI at `http://<nat-ip>:5000` and the dashboard.

1. **Add** `Firewall`, `network`, `5`. Within 5 s **Items** +1, **Total quantity** +5, the *network*
   bar grows, the row appears, and the traffic panels tick.
2. **Edit qty** on a row (PUT) and **Delete** one. The numbers follow.

### 9.3 Bring in the phones

1. Phones join the Wi-Fi **`Rivan-Lab-m`** (stay connected when it says *No internet*; mobile data
   off).
2. Open **`http://10.m.1.150:8080`**, type a name, and tap GET / POST / PUT / DELETE. Each tap
   shows on the dashboard within 5 seconds, and the name appears in **Top callers**.
3. **Ping** the VM from a phone: any free ping app works (search *ping* in the app store), target
   `10.m.1.150`. The **Requests per second by method** panel grows a **PING** line.

> **Talk point:** the phones never touch the database. Taps go nginx → API → SQL; pings go to the
> VM's network, where the ping logger writes them down. Two different paths, one table, one
> dashboard.

### 9.4 Build a panel by hand

1. On **Lab Inventory**, click **Edit → Add → Visualization**, data source **Inventory DB**.
2. Switch the query from **Builder** to **Code** and type:

   ```sql
   SELECT category, count(*) AS items
   FROM items GROUP BY category ORDER BY category
   ```

3. Set **Format** to **Table**, **Run query**, then change the visualization (top right) to
   **Pie chart**. Title it `Items per category`, **Save dashboard**.

**Checkpoint 2:** taps and pings from the phones show on the dashboard within 5 s, by name for taps.

---

## 10. The HTTP flood script: `loadtest.sh`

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
#   bash loadtest.sh http://10.12.1.50:8080/api/items 2000 50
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
echo "With the rate limit on (phone/default.conf step 9), 'Rejected (429)' rises instead."
```

Install Apache Bench once (the script falls back to `curl` without it):

```bash
sudo apt-get install -y apache2-utils
```

---

# Part C. The demo: normal traffic, the flood, the defence

Keep the dashboard on screen (time range **Last 15 minutes**, refresh **5s**).

## C1. Normal traffic

Phones on `Rivan-Lab-m` tap the phone remote and ping `10.m.1.150` for a minute. Every method,
including **PING**, has its own line; **Top callers** lists the phone names and the AP's address
for the pings.

## C2. HTTP flood (protection off)

On the VM:

```bash
cd ~/inventory-lab
bash loadtest.sh http://localhost:8080/api/items 3000 60
```

- **Requests / sec** turns red,
- **Requests per second by method** spikes on `GET`,
- **Response time** climbs: the app handles 32 requests at once and the rest wait,
- **Top callers** shows `loadtest` far above the phones,
- **Rejected (429)** stays 0: nothing stops the flood yet.

Phones feel the app slow down while it runs.

## C3. Ping flood (protection off)

On the VM (flood ping needs `sudo`):

```bash
sudo ping -f -c 5000 10.m.1.150
```

The **PING** line jumps. The phones' pings still get answered, but the dashboard shows how much of
the traffic is now flood.

> **Talk point:** `ping -f` sends pings as fast as replies come back. A real ICMP flood comes from
> many machines at once, at a server that never agreed to it. Here it's your own lab VM, so it's a
> measurement.

## C4. The defences

**HTTP: rate limit in nginx.**

```bash
nano phone/default.conf          # remove the # in front of:  limit_req zone=perip burst=10 nodelay;
docker compose restart phone
bash loadtest.sh http://localhost:8080/api/items 3000 60
```

**Rejected (429)** climbs and **Response time** stays flat: nginx answers the excess itself with a
cheap `429`, and the app only gets what passes the limit.

**Pings: limit them in the VM's firewall** (at most 5 a second from each address):

```bash
sudo iptables -I INPUT -p icmp --icmp-type echo-request -m hashlimit --hashlimit-name ping \
  --hashlimit-mode srcip --hashlimit-above 5/second --hashlimit-burst 10 -j DROP
sudo ping -f -c 5000 10.m.1.150     # most pings now get no reply
```

The **PING** line drops to a trickle: the firewall throws away the flood before the ping logger (or
anything else) sees it, and `ping` reports heavy packet loss.

> **Ask:** "The flood still arrives. What changed?" The cheap layer in front (nginx, the firewall)
> turns the excess away, so the expensive parts never see it. Real DDoS protection does the same
> further out: CDNs, cloud firewalls, load balancers.

> Through the AP all phones share one address, so with the limits on they share one allowance:
> phones can get 429s or lost pings during the flood. Use it: a blunt limit also blocks real users,
> which is why real systems limit per user or per API key.

## C5. Reset

```bash
sudo iptables -D INPUT -p icmp --icmp-type echo-request -m hashlimit --hashlimit-name ping \
  --hashlimit-mode srcip --hashlimit-above 5/second --hashlimit-burst 10 -j DROP
nano phone/default.conf          # put the # back in front of limit_req
docker compose restart phone
docker compose exec db psql -U lab -d inventory -c "TRUNCATE requests;"   # clear the traffic log
```

The firewall rule is also gone after a reboot.

**Checkpoint 3:** with the defences off, the floods drive the graphs up; with them on, 429s rise,
response time stays flat and the PING line drops.

Only ever flood your own lab VM.

---

## Daily use

| Task | Command (in `~/inventory-lab`) |
|---|---|
| Stop everything, keep the data | `docker compose down` |
| Start again | `docker compose up -d` (it also starts by itself when the VM boots) |
| Rebuild after editing `app.py` or the PC UI | `docker compose up -d --build api` |
| Reload the phone page or `default.conf` | `docker compose restart phone` |
| Rebuild after editing `pinglog.py` | `docker compose up -d --build pinglog` |
| Reload Grafana after editing a provisioning file | `docker compose restart grafana` |
| Open the database shell | `docker compose exec db psql -U lab -d inventory` |
| Clear the traffic log | `docker compose exec db psql -U lab -d inventory -c "TRUNCATE requests;"` |
| Delete everything, data included (re-runs `init.sql`) | `docker compose down -v` |

## Checklist

| # | Check | How |
|---|---|---|
| 1 | AP WAN reachable | On the VM: `ping -c 2 10.m.1.200` |
| 2 | VM addresses | `ip -br a`: `ens33 10.m.1.150`, `ens34` NAT |
| 3 | All five services up | `docker compose ps`: `db` healthy; `api`, `phone`, `pinglog`, `grafana` running |
| 4 | API logs requests | `curl -s localhost:5000/api/items`; a new row in `requests` |
| 5 | Ping logger works | `ping -c 5 10.m.1.150`; `PING` rows in `requests` |
| 6 | Phone on the Wi-Fi reaches the app | `http://10.m.1.150:8080` opens on a phone on `Rivan-Lab-m` |
| 7 | Grafana follows | taps and pings show within 5 s |
| 8 | Floods visible | `loadtest.sh` and `ping -f` raise the graphs |
| 9 | Defences work | nginx limit → 429s rise; firewall limit → PING line drops |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Phone can't open `http://10.m.1.150:8080` | Phone not on `Rivan-Lab-m`, or it left for mobile data | Join `Rivan-Lab-m`, keep it connected, mobile data off |
| Phone on the Wi-Fi but still can't reach it | AP's WAN port not in the switch, wrong WAN IP, or AP in AP/bridge mode | A1: Router mode, WAN `10.m.1.200/24` in the switch; from the VM `ping 10.m.1.200` |
| Phones get odd addresses or drop off the Wi-Fi | An AP's **LAN** port is in the shared switch (DHCP servers fighting) | Only WAN ports go into the switch |
| `docker compose up` stops at *pull access denied* or *timeout* | No internet on the VM | `ping -c 3 google.com`; Network Adapter 2 must be NAT |
| *port is already allocated* | Port 3000, 5000, 5432 or 8080 in use | `docker ps`, or change the left port in `docker-compose.yml` |
| `pinglog` keeps restarting / no PING rows | It can't reach the database, or no NET_RAW | `docker compose logs pinglog`; check `network_mode: host`, `cap_add: NET_RAW` and the `127.0.0.1:5432:5432` line |
| Pings answered but not on the dashboard | Time range too narrow, or the firewall limit is still on | **Last 15 minutes**; `sudo iptables -L INPUT -n` and remove the rule (C5) |
| Phone page loads but buttons show *failed* | nginx can't reach the API | `docker compose logs phone`; check `proxy_pass http://api:5000` |
| `api` keeps restarting | A typo in `app.py` | `docker compose logs api` shows the Python error and line |
| UI shows nothing, `/api/items` returns 500 | Tables missing: `init.sql` only runs on an empty volume | Fix `db/init.sql`, then `docker compose down -v && docker compose up -d` (deletes data) |
| Grafana panels say *No data* | Data source can't reach the DB, or time range too narrow | Inventory DB → **Save & test**; **Last 15 minutes**; `docker compose restart grafana` |
| Dashboard **Lab Inventory** isn't there | JSON error in `inventory.json` | `docker compose logs grafana \| grep -i dashboard` |
| 429s never appear in C4 | `limit_req` still commented, or phone not restarted | Remove the `#`, then `docker compose restart phone` |
| `ping -f` says *Operation not permitted* | Flood ping needs root | `sudo ping -f …` |
| Grafana login fails with `C1sc0123` | The `grafana-data` volume kept an old password | `docker compose exec grafana grafana cli admin reset-admin-password C1sc0123` |
