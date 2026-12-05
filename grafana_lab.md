# Grafana lab: a live dashboard and a CRUD web UI

Students build a small **inventory app** on their Rivan VM and watch it in **Grafana**. The web UI adds (POST), lists (GET) and removes (DELETE) items in a PostgreSQL table. Grafana reads the same table and refreshes every 5 seconds, so each click shows up on the dashboard.

Do this after [conf.md](conf.md) (or [homesetup.md](homesetup.md)): the VM must have internet and Docker.

**Time:** about 60 minutes. Downloading the images takes 2 to 5 minutes; the rest is typing files.

---

## At a glance

| Item | Value |
|---|---|
| VM address (`<vm-ip>` below) | `10.m.1.50` (Bridged), or `208.8.8.50` if the VM uses [VMware NAT](conf.md#31-no-classroom-router-internet-through-vmware-nat) |
| Project folder | `~/inventory-lab` |
| Inventory UI | `http://<vm-ip>:5000` |
| Grafana | `http://<vm-ip>:3000`, user **`admin`**, password **`C1sc0123`** |
| Database | PostgreSQL 16, database `inventory`, user `lab`, password `labpass` (only reachable inside Docker) |

```
 Windows browser                         Rivan VM (Docker, folder ~/inventory-lab)
 ┌──────────────────────┐               ┌───────────────────────────────────────────────┐
 │ http://<vm-ip>:5000  │── GET ───────▶│ api      Flask :5000 ──SELECT/INSERT/DELETE─┐ │
 │ (inventory UI)       │── POST ──────▶│                                             ▼ │
 │                      │── DELETE ────▶│                            db  PostgreSQL :5432│
 │ http://<vm-ip>:3000  │◀─ dashboard ──│ grafana  :3000 ──── SELECT every 5 s ───────┘ │
 │ (Grafana)            │               └───────────────────────────────────────────────┘
 └──────────────────────┘
```

| UI action | HTTP request | SQL it runs | What Grafana shows within 5 s |
|---|---|---|---|
| Open the page, **Refresh** | `GET /api/items` | `SELECT … FROM items` | nothing changes |
| **Add** | `POST /api/items` | `INSERT INTO items …` | totals go up, new row in the table |
| **Delete** | `DELETE /api/items/<id>` | `DELETE FROM items WHERE id = …` | totals go down, row disappears |

> **Talk point:** the UI and Grafana never talk to each other. They share one database. That's how most monitoring works: the app writes data, the dashboard reads it.

---

## 1. Check the VM

In SecureCRT (or the VMware console):

```bash
ping -c 3 google.com        # internet, needed to download the images
docker --version
docker compose version
sudo ss -tlnp | grep -E ':(3000|5000) '     # no output = both ports are free
```

| Result | Fix |
|---|---|
| `ping` fails | Fix the network first: [conf.md Part 3](conf.md#3-check-the-internet-from-the-vm) |
| `docker: command not found` | Run `sudo bash rivan-install.sh` again (conf.md Part 6) |
| `permission denied ... docker.sock` | `exit` and reconnect, so the docker group applies |
| A line for port 3000 or 5000 | Something already uses it. `docker ps` shows what. Stop it, or change the **left** port number in step 3 (for example `"3001:3000"`) |

## 2. Create the project folder

```bash
mkdir -p ~/inventory-lab/{db,app/static,grafana/provisioning/datasources,grafana/provisioning/dashboards,grafana/dashboards}
cd ~/inventory-lab
```

At the end of step 5 the folder holds these files:

```
inventory-lab/
├── docker-compose.yml                              runs the three containers
├── db/init.sql                                     creates the items table
├── app/
│   ├── Dockerfile                                  builds the API image
│   ├── requirements.txt                            Python packages
│   ├── app.py                                      the GET / POST / DELETE API
│   └── static/index.html                           the web UI
└── grafana/
    ├── provisioning/datasources/postgres.yml       connects Grafana to the database
    ├── provisioning/dashboards/provider.yml        loads dashboards from a folder
    └── dashboards/inventory.json                   the ready-made dashboard
```

Create every file the same way: `nano <path>`, paste the contents, then **Ctrl+O**, **Enter**, **Ctrl+X**. Run all `nano` commands from `~/inventory-lab`.

---

## 3. The database and Grafana (Docker Compose)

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

The database has no `ports:` line on purpose: only the `api` and `grafana` containers can reach it, by the name `db`.

### 3.2 `db/init.sql`

PostgreSQL runs this once, the first time the `dbdata` volume is empty.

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

INSERT INTO items (name, category, quantity) VALUES
    ('Catalyst 2960 switch', 'network', 4),
    ('ISR 4321 router',      'network', 2),
    ('Raspberry Pi 5',       'compute', 6),
    ('1 TB SSD',             'storage', 3);
```

### 3.3 Grafana data source: `grafana/provisioning/datasources/postgres.yml`

Grafana reads this at start-up and creates the **Inventory DB** data source, so nobody types connection details by hand.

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

Four panels, refreshed every 5 seconds. Step 7 shows how to build one of these by hand.

```bash
nano grafana/dashboards/inventory.json
```

```json
{
  "uid": "lab-inventory",
  "title": "Lab Inventory",
  "refresh": "5s",
  "time": { "from": "now-24h", "to": "now" },
  "schemaVersion": 39,
  "panels": [
    {
      "id": 1,
      "type": "stat",
      "title": "Items",
      "gridPos": { "x": 0, "y": 0, "w": 6, "h": 6 },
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
      "gridPos": { "x": 6, "y": 0, "w": 6, "h": 6 },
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
      "type": "barchart",
      "title": "Quantity by category",
      "gridPos": { "x": 12, "y": 0, "w": 12, "h": 9 },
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
      "id": 4,
      "type": "timeseries",
      "title": "Items added per minute",
      "gridPos": { "x": 0, "y": 6, "w": 12, "h": 9 },
      "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
      "targets": [
        {
          "refId": "A",
          "datasource": { "type": "grafana-postgresql-datasource", "uid": "inventory-db" },
          "editorMode": "code",
          "format": "time_series",
          "rawQuery": true,
          "rawSql": "SELECT date_trunc('minute', created_at) AS time, count(*) AS added FROM items WHERE $__timeFilter(created_at) GROUP BY 1 ORDER BY 1"
        }
      ]
    },
    {
      "id": 5,
      "type": "table",
      "title": "All items",
      "gridPos": { "x": 0, "y": 15, "w": 24, "h": 10 },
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

> `$__timeFilter(created_at)` is a Grafana macro. Grafana replaces it with the time range picked at the top right of the dashboard, for example `created_at BETWEEN '…' AND '…'`.

---

## 4. The API: GET, POST, DELETE (Flask)

### 4.1 `app/requirements.txt`

```bash
nano app/requirements.txt
```

```text
flask==3.0.3
psycopg[binary]==3.2.3
```

### 4.2 `app/Dockerfile`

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
CMD ["python", "app.py"]
```

### 4.3 `app/app.py`

```bash
nano app/app.py
```

```python
import os

import psycopg
from flask import Flask, jsonify, request, send_from_directory
from psycopg.rows import dict_row

DATABASE_URL = os.environ["DATABASE_URL"]
app = Flask(__name__, static_folder="static")


def db():
    # One connection per request. Leaving the "with" block commits and closes it.
    return psycopg.connect(DATABASE_URL, row_factory=dict_row)


@app.get("/")
def index():
    return send_from_directory(app.static_folder, "index.html")


# GET: list every item
@app.get("/api/items")
def list_items():
    with db() as conn:
        rows = conn.execute(
            "SELECT id, name, category, quantity, "
            "to_char(created_at, 'YYYY-MM-DD HH24:MI:SS') AS created_at "
            "FROM items ORDER BY id DESC"
        ).fetchall()
    return jsonify(rows)


# GET: one item
@app.get("/api/items/<int:item_id>")
def get_item(item_id):
    with db() as conn:
        row = conn.execute(
            "SELECT id, name, category, quantity FROM items WHERE id = %s", (item_id,)
        ).fetchone()
    if row is None:
        return jsonify(error="item not found"), 404
    return jsonify(row)


# POST: add an item from JSON {"name": ..., "category": ..., "quantity": ...}
@app.post("/api/items")
def create_item():
    data = request.get_json(silent=True) or {}
    name = str(data.get("name", "")).strip()
    category = str(data.get("category", "")).strip().lower()
    try:
        quantity = int(data.get("quantity", 0))
    except (TypeError, ValueError):
        return jsonify(error="quantity must be a whole number"), 400
    if not name or not category or quantity < 0:
        return jsonify(error="name and category are required, quantity must be 0 or more"), 400

    with db() as conn:
        row = conn.execute(
            "INSERT INTO items (name, category, quantity) VALUES (%s, %s, %s) "
            "RETURNING id, name, category, quantity",
            (name, category, quantity),
        ).fetchone()
    return jsonify(row), 201


# DELETE: remove one item by id
@app.delete("/api/items/<int:item_id>")
def delete_item(item_id):
    with db() as conn:
        deleted = conn.execute("DELETE FROM items WHERE id = %s", (item_id,)).rowcount
    if deleted == 0:
        return jsonify(error="item not found"), 404
    return "", 204


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
```

> **Ask:** "Why `%s` and a tuple instead of putting the name straight into the SQL string?" The driver sends the values separately from the SQL, so a name like `x'); DROP TABLE items; --` is stored as text and never runs. That's how you stop SQL injection.

---

## 5. The web UI: `app/static/index.html`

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
    body { font-family: system-ui, sans-serif; max-width: 800px; margin: 2rem auto; padding: 0 1rem; color: #1f2937; }
    form { display: flex; flex-wrap: wrap; gap: .5rem; margin-bottom: .5rem; }
    input, select, button { font: inherit; padding: .4rem .6rem; }
    table { width: 100%; border-collapse: collapse; }
    th, td { text-align: left; padding: .4rem; border-bottom: 1px solid #e5e7eb; }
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
        const del = document.createElement('button');
        del.textContent = 'Delete';
        del.onclick = () => remove(item.id);
        const td = document.createElement('td');
        td.append(del);
        tr.append(td);
        rows.append(tr);
      }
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

## 6. Start it and test the API

```bash
cd ~/inventory-lab
docker compose up -d --build
docker compose ps
```

`db` must show **healthy**, and `api` and `grafana` **running**. If one keeps restarting, `docker compose logs api` (or `grafana`) shows why.

Test each method from the VM with `curl`:

```bash
# GET all items
curl -s localhost:5000/api/items

# POST a new item (prints the new item with its id)
curl -s -X POST localhost:5000/api/items \
  -H 'Content-Type: application/json' \
  -d '{"name":"Access point","category":"network","quantity":3}'

# GET one item (use the id the POST printed)
curl -s localhost:5000/api/items/5

# DELETE it (HTTP/1.1 204 = deleted, 404 = no such id)
curl -s -i -X DELETE localhost:5000/api/items/5 | head -1

# A bad POST is refused with 400
curl -s -X POST localhost:5000/api/items -H 'Content-Type: application/json' -d '{"name":""}'
```

The same calls from **Windows PowerShell**:

```powershell
Invoke-RestMethod http://<vm-ip>:5000/api/items
Invoke-RestMethod http://<vm-ip>:5000/api/items -Method Post -ContentType 'application/json' -Body '{"name":"Patch cable","category":"network","quantity":20}'
Invoke-RestMethod http://<vm-ip>:5000/api/items/6 -Method Delete
```

**Checkpoint 1:** `curl -s localhost:5000/api/items` prints the four sample items as JSON.

---

## 7. Grafana

### 7.1 Sign in and open the dashboard

1. On Windows, open **`http://<vm-ip>:3000`**.
2. Sign in as **`admin`** / **`C1sc0123`**.
3. Open **Dashboards → Lab → Lab Inventory**.

Check the data source too: **Connections → Data sources → Inventory DB → Save & test** must say *Database Connection OK*.

> Without provisioning (step 3.3), students would add it by hand: **Connections → Data sources → Add data source → PostgreSQL**, Host `db:5432`, Database `inventory`, User `lab`, Password `labpass`, TLS/SSL Mode `disable`, then **Save & test**. Do it once on the instructor PC to show where the settings live.

### 7.2 Watch the UI change the dashboard

Put the two browser windows side by side:

1. Left: the UI at **`http://<vm-ip>:5000`**. Right: the Grafana dashboard.
2. **Add** `Firewall`, category `network`, quantity `5`. Within 5 seconds **Items** goes up by 1, **Total quantity** by 5, the *network* bar grows, and the row appears in **All items**.
3. **Delete** the row. The numbers go back down.
4. Add three items quickly. The **Items added per minute** line shows the spike.

**Checkpoint 2:** every Add and Delete in the UI shows up on the dashboard within 5 seconds.

### 7.3 Build a panel by hand

Students add a pie chart of items per category to the same dashboard:

1. On **Lab Inventory**, click **Edit → Add → Visualization**.
2. Data source: **Inventory DB**.
3. Below the query, switch from **Builder** to **Code** and type:

   ```sql
   SELECT category, count(*) AS items
   FROM items
   GROUP BY category
   ORDER BY category
   ```

4. Set **Format** to **Table** and click **Run query**.
5. At the top right, change the visualization to **Pie chart**. Under **Value options → Show**, choose **All values**.
6. Title: `Items per category`. Click **Save dashboard**, then **Back to dashboard**.
7. Add an item in the UI with a new category, such as `other`, and watch a new slice appear.

> **Ask:** "Why does the pie use `count(*)` but the bar chart `sum(quantity)`?" One counts rows (how many kinds of item), the other adds up the quantity column (how many pieces in stock). Same table, different question.

---

## Daily use

| Task | Command (in `~/inventory-lab`) |
|---|---|
| Stop everything, keep the data | `docker compose down` |
| Start again | `docker compose up -d` |
| Rebuild after editing `app.py` or `index.html` | `docker compose up -d --build api` |
| Reload Grafana after editing a provisioning file | `docker compose restart grafana` |
| Open the database shell | `docker compose exec db psql -U lab -d inventory` |
| Delete everything, including the data (starts again from `init.sql`) | `docker compose down -v` |

## Instructor checklist

| # | Check | How |
|---|---|---|
| 1 | All three containers up | `docker compose ps`: `db` healthy, `api` and `grafana` running |
| 2 | API answers | `curl -s localhost:5000/api/items` |
| 3 | UI opens from Windows | `http://<vm-ip>:5000` |
| 4 | Grafana data source works | Inventory DB → **Save & test** |
| 5 | Dashboard follows the UI | Add and delete an item, the panels change within 5 s |
| 6 | Hand-built panel saved | **Items per category** pie on Lab Inventory |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `docker compose up` stops at *pull access denied* or *timeout* | No internet on the VM | `ping -c 3 google.com`; fix the network ([conf.md 3.1](conf.md#31-no-classroom-router-internet-through-vmware-nat) if there's no router) |
| *port is already allocated* | Port 3000 or 5000 is in use | `docker ps` to find it, or change the left port in `docker-compose.yml` |
| Browser can't open `:5000` or `:3000`, but `curl localhost:5000` works on the VM | Wrong address, or Windows can't reach the VM | Use the VM's own address (`ip -br a`). On NAT, open `208.8.8.50`, not `10.m.1.50` |
| `api` keeps restarting | A typo in `app.py` | `docker compose logs api` shows the Python error and line number |
| UI shows nothing, `/api/items` returns 500 | The table doesn't exist: `init.sql` only runs on an empty volume | Fix `db/init.sql`, then `docker compose down -v && docker compose up -d` (deletes the data) |
| Grafana panels say *No data* or *db query error* | Data source can't reach the database | Inventory DB → **Save & test**. Check `postgres.yml` matches the compose file, then `docker compose restart grafana` |
| Dashboard **Lab Inventory** isn't there | JSON error in `inventory.json`, or the volume path is wrong | `docker compose logs grafana \| grep -i dashboard` |
| Dashboard doesn't change until you press F5 | Auto-refresh is off | Top right refresh menu: **5s** |
| Grafana login fails with `C1sc0123` | The `grafana-data` volume was created with another password | `docker compose exec grafana grafana cli admin reset-admin-password C1sc0123` |
