# DDoS lab: your own Wi-Fi, a phone remote, pings and a flood on your own Grafana

> **A separate lab.** It isn't part of the Rivan Console setup and doesn't run on the Rivan Console
> VM. Each student uses a second VM, **`DDoS-Lab-m`** at **`10.m.1.150`**, and their own
> **Access Point** (Cisco Aironet 2700, managed at **`10.m.10.3`**), set up by a Python script.

The **mobile app comes prebuilt**: a small inventory API, its database, the phone remote and a
**ping logger**, packed in one folder that the student copies to their VM and starts. Their Access
Point makes a Wi-Fi network. Phones join it, open the phone remote, tap **GET / POST / PUT /
DELETE** and **ping** the VM, and every tap and ping lands in the database.

The student then builds **Grafana from scratch**: adds it to the stack, connects it to the
database and builds the dashboard panel by panel, so every tap and ping shows up within 5 seconds.
Finally the student floods the app, watches the dashboard react, and turns on the defences.

```
            Classroom switch (lab LAN, 10.m.1.x)
               │                              │
         PC m (wired)                 Access Point m: Cisco Aironet 2700 (a bridge)
               │  autowifi.py (telnet) ──▶  management 10.m.10.3
           VMware                             │ Wi-Fi "Grafana-m" (password C1sc0123)
             DDoS-Lab-m VM                    │
               Bridged 10.m.1.150 ◀───────────┴── phones: HTTP :8080 (taps), ping
               NAT     internet (installs only)
               Docker: db · api · phone (nginx :8080) · pinglog · grafana :3000
```

**How a tap or a ping reaches Grafana:**

| Phone does | Goes to | Becomes |
|---|---|---|
| Taps GET / POST / PUT / DELETE on the phone remote | nginx :8080 → Flask API → PostgreSQL | one row in `requests` (method, status, time, caller) |
| Pings `10.m.1.150` | the VM itself; the **ping logger** sees it | one row in `requests` with method **PING** |
| (Grafana) | reads `requests` and `items` every 5 seconds | the panels move |

> **The AP is a bridge, not a router.** Its Wi-Fi and its cable are one network: phones that join
> `Grafana-m` land on the classroom network the AP is plugged into. The AP hands out **no**
> addresses; phones get theirs from the classroom network, and must be able to reach the VM at
> `10.m.1.150`. Each phone keeps its own address, so Grafana's *Top callers* shows every phone
> separately, pings included. The phone remote also asks each phone for a **name**.

> **Before class, test one phone.** Join `Grafana-m`, check *Wi-Fi details* shows an address, and
> open `http://10.m.1.150:8080`. *Refused* (lab not running yet) or the page = it reaches the VM.
> *Timed out* or no address = the classroom network doesn't give the Wi-Fi addresses or doesn't route
> to `10.m.1.x`: ask whoever manages the core switch.

**Time:** about 30 minutes for the AP and the VM, 15 minutes to start the prebuilt app, 45 minutes
to build Grafana, 20 minutes for the demo.

| Part | Who | What |
|---|---|---|
| A | Student | The Access Point and the VM |
| B | **Prebuilt** | Copy the mobile app to the VM, start it, test it with a phone |
| C | Student, from scratch | Grafana: add it, connect the database, build the dashboard |
| D | Everyone | The demo: normal traffic, HTTP flood, ping flood, the defences |

---

## At a glance

| Item | Value (PC number `m`) | PC 1 |
|---|---|---|
| Lab VM | `DDoS-Lab-m`, user `rivan`, password `C1sc0123` | `DDoS-Lab-1` |
| VM address on the lab LAN (Bridged adapter) | `10.m.1.150` | `10.1.1.150` |
| Access Point | Cisco Aironet 2700 (autonomous), management `10.m.10.3` (telnet) | `10.1.10.3` |
| Access Point Wi-Fi | `Grafana-m`, WPA2 password `C1sc0123` | `Grafana-1` |
| AP setup | `ddos_lab_files/autowifi.py` + `autoAP-temp.json` (`"monitor": m`) | `"monitor": 1` |
| Phone addresses | from the classroom network (the AP hands out none) | |
| Phone remote (from phones) | `http://10.m.1.150:8080` | `http://10.1.1.150:8080` |
| Grafana (from phones), after Part C | `http://10.m.1.150:3000`, `admin` / `admin` at first sign-in, then set `C1sc0123` | |
| From the student's own PC | the VM's **NAT address** (NAT adapter): `http://<nat-ip>:3000`, `:5000`, `:8080` | |
| Project folder | `~/inventory-lab` (from `ddos_lab_files/inventory-lab.tar.gz`) | |
| Database | PostgreSQL 16, `inventory`, user `lab` / `labpass`, only reachable on the VM | |

The PC's own browser can't open `10.m.1.150` (Windows has no address on the lab LAN), so on the PC
use the VM's NAT address. Phones use `10.m.1.150`.

---

# Part A. The Access Point and the VM

## A1. Set up the Access Point (once per student)

The classroom APs are **Cisco Aironet 2700** in **autonomous** (stand-alone) mode. It isn't a home
router: no WAN port, no *Router mode*. It's a **bridge**: whatever joins its Wi-Fi lands on the
network its cable is plugged into. Each AP already has a management address, **`10.m.10.3`**, so
you set it up from the PC with a Python script over the network: no console cable needed.

### A1.1 Cable it

Plug the AP's Ethernet port (**GigabitEthernet0**, PoE) into its classroom switch port. The PoE
switch powers it; wait about 2 minutes for it to boot.

Optional, from the switch's console: `show cdp neighbors` lists it (`ap … AIR-SAP27 … Gig 0`).
`AIR-SAP…` means **autonomous** (good). `AIR-CAP…` means *lightweight*: it needs a Cisco Wireless
LAN Controller and can't be used on its own.

### A1.2 Run the script

The two files are in `ddos_lab_files/`: **`autowifi.py`** and **`autoAP-temp.json`**. Copy both into
one folder on the PC, then:

1. **Set your number.** Open `autoAP-temp.json` and change `"monitor": 1` to your PC number. Every
   `<M>` in the file follows it: the AP address `10.<M>.10.3`, the Wi-Fi `Grafana-<M>` and VLAN `<M>`.

   ```json
   {
       "monitor": 1,
       "aironetInfo": {
           "device_type": "cisco_ios_telnet",
           "host": "10.<M>.10.3",
           "username": "admin",
           "password": "pass",
           "secret": "pass"
       },
       "aironetConfig": {
           "ssid": "Grafana-<M>",
           "authentication": "open",
           "key-man": "wpa version 2",
           "wifi-pass": "C1sc0123",
           "encr-mod": "aes-ccm",
           "radios": ["Dot11Radio0", "Dot11Radio1"],
           "vlan": "<M>"
       }
   }
   ```

   `username`, `password` and `secret` are the AP's telnet login and enable password: use the ones
   your AP was set up with.

2. **Check the AP answers** (PowerShell, in that folder):

   ```powershell
   ping 10.<M>.10.3
   pip install netmiko          # once
   ```

3. **See the commands first**, without connecting:

   ```powershell
   python autowifi.py --dry-run
   ```

   For PC 1 it prints:

   ```
   configure terminal
   dot11 ssid Grafana-1
    vlan 1
    authentication open
    authentication key-management wpa version 2
    wpa-psk ascii 0 C1sc0123
    guest-mode
   exit
   interface Dot11Radio0
    encryption mode ciphers aes-ccm
    encryption vlan 1 mode ciphers aes-ccm
    ssid Grafana-1
    no shutdown
   exit
   interface Dot11Radio0.1
    encapsulation dot1q 1 native
    bridge-group 1
   exit
   interface Dot11Radio1
    encryption mode ciphers aes-ccm
    encryption vlan 1 mode ciphers aes-ccm
    ssid Grafana-1
    no shutdown
   exit
   interface Dot11Radio1.1
    encapsulation dot1q 1 native
    bridge-group 1
   exit
   end
   ```

4. **Push it:**

   ```powershell
   python autowifi.py
   ```

   Close any telnet window you have open to the AP first: the AP has only a few telnet lines. It
   logs in over telnet, enters enable mode, sends the commands, prints the AP's replies and the
   resulting config, and saves both to `show_run_output.txt`.

| Command | Why |
|---|---|
| `dot11 ssid Grafana-<M>` … `guest-mode` | The Wi-Fi name, mapped to VLAN `<M>`, WPA2 with password `C1sc0123`, and broadcast the name |
| `interface Dot11Radio0` / `Dot11Radio1` | 2.4 GHz and 5 GHz: AES encryption (also for VLAN `<M>`), the SSID, and switch the radio on |
| `interface Dot11Radio0.<M>` / `Dot11Radio1.<M>` | VLAN `<M>` on each radio: `native` (untagged), `bridge-group 1` joins it to the AP's wired side |

The script doesn't touch the AP's address (`BVI1`), its wired port or DHCP, so the telnet session
stays up the whole time. Because VLAN `<M>` is **native**, Wi-Fi traffic leaves the AP untagged on
the same wire as its management address.

**Messages in the output (normal):** `%DOT11-5-EXPECTED_RADIO_RESET`, `%DOT11-6-FREQ_SCAN …
Scanning frequencies`, `%DOT11-6-FREQ_USED … selected`, and the radios going down/up once. The
2.4 GHz radio scans about 30 seconds before the Wi-Fi appears there.

**Saving:** the script doesn't `write memory`, so the Wi-Fi lives in running memory only. After an
AP reboot or power cut it's gone: run `python autowifi.py` again. To keep it, telnet in
(`telnet 10.<M>.10.3`), `enable`, `write memory`.

**No network to the AP?** The same commands work pasted by hand over the console cable: AP
**CONSOLE** port, SecureCRT serial 9600 8-N-1, `enable`, then the dry-run output. The prompt must say
`ap#`; if it says `Switch#`, the cable is in the switch.

### A1.3 Check it

`show_run_output.txt` shows the `dot11 ssid Grafana-<M>` block and both radios without `shutdown`.
On a phone, **`Grafana-<M>`** appears; join it with `C1sc0123` and check *Wi-Fi details* shows an
address. The Wi-Fi has no internet; that's expected. Tell students to **stay connected** (Android:
*Keep Wi-Fi connection*) and switch **mobile data off** during the lab.

> **Before the lab is built,** opening `http://10.m.1.150:8080` on the phone gives
> **`ERR_CONNECTION_REFUSED`**. That's a good sign: the phone reached the VM and the VM said
> "nothing on port 8080 yet". A *timeout* means the phone can't reach the VM.

**Undo it** (practice and redo): `reload` on the AP and answer **`no`** to *Save?* brings back the
saved config. Or, without a reboot, `no dot11 ssid Grafana-<M>`, `no interface Dot11Radio0.<M>`, `no interface
Dot11Radio1.<M>` and `shutdown` on both radios.

**Forgot the AP's password?** Ask whoever configured it first. Otherwise, with the console open,
hold the AP's **MODE** button while you unplug and replug its Ethernet (power), keep holding about
20 seconds, then release. Depending on the AP, it either stops at an `ap:` boot prompt (there,
`flash_init`, `rename flash:config.txt flash:config.old`, `boot` lets you log in with `Cisco`
and rename it back) or comes up with factory defaults (which also removes `10.m.10.3`).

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
| Network | Two adapters. The one with *autoconfiguration failed* (the Bridged one, usually `ens33`) → **Edit IPv4 → Manual**: Subnet `10.m.1.0/24`, Address `10.m.1.150`, Gateway **empty**, Name servers `8.8.8.8,1.1.1.1`. Leave the DHCP one (NAT, usually `ens34`) as it is |
| Proxy / mirror | empty; wait for the mirror test to pass |
| Storage | Use an entire disk, **untick** *Set up this disk as an LVM group* |
| Profile | name `Rivan`, server `ddos-lab-m`, user `rivan`, password `C1sc0123` |
| Ubuntu Pro | Skip for now |
| SSH | tick **Install OpenSSH server** |
| Snaps | none (not *docker*) |

**Reboot Now** and log in as `rivan`. Check:

```bash
ip -br a              # Bridged adapter 10.m.1.150/24, NAT adapter a NAT address (write it down: <nat-ip>)
ping -c 2 8.8.8.8     # internet, through the NAT adapter
ping -c 2 10.m.10.3   # your Access Point (through the classroom gateway 10.m.1.4)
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
| `10.m.10.3` fails | The AP is still booting, its cable isn't in, or the classroom network doesn't route `10.m.1.x` ↔ `10.m.10.x`. Not needed for the lab itself: what matters is that phones reach `10.m.1.150` |

> Before you zip or copy this VM, untick **VM → Settings → CD/DVD → Connected** and **Connect at
> power on**, so the copy doesn't look for the ISO on another PC.

### A2.1 Already have an Ubuntu VM? Convert it instead of reinstalling

A VM that already has Docker (and maybe Grafana) can become `DDoS-Lab-m` without a reinstall.

1. VMware → **VM → Settings → Add… → Network Adapter** → **Bridged**, *Replicate…* unticked,
   *Connect at power on*. Keep the existing NAT adapter.
2. Boot it and find the adapter names:

   ```bash
   ip -br a      # the NAT adapter has an address (e.g. 208.8.8.x); the new one has none (e.g. ens37)
   ```

3. Give the new adapter `10.m.1.150` (set `M`, `LAN` and `NAT` to match what `ip -br a` showed):

   ```bash
   M=1
   LAN=ens37      # the new Bridged adapter (no address yet)
   NAT=ens33      # the adapter that already has the NAT address
   sudo mkdir -p /etc/netplan/backup
   sudo sh -c 'mv /etc/netplan/*.yaml /etc/netplan/backup/'
   echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
   sudo tee /etc/netplan/60-lab.yaml >/dev/null <<EOF
   network:
     version: 2
     ethernets:
       $NAT:
         dhcp4: true
         dhcp4-overrides:
           route-metric: 100
       $LAN:
         dhcp4: false
         addresses: [10.$M.1.150/24]
         nameservers:
           addresses: [8.8.8.8, 1.1.1.1]
   EOF
   sudo chmod 600 /etc/netplan/60-lab.yaml
   sudo netplan apply
   ip -br a       # LAN adapter 10.m.1.150/24, NAT adapter its old address
   ```

The old netplan files are kept in `/etc/netplan/backup/`. In the rest of this guide, "the Bridged
adapter" is `ens37` on a converted VM and `ens33` on a fresh install.

---

# Part B. The mobile app (prebuilt)

The instructor ships the phone side ready-made in `ddos_lab_files/inventory-lab.tar.gz`. It runs
four containers:

| Service | Port | Does |
|---|---|---|
| `db` | `127.0.0.1:5432` (VM only) | PostgreSQL: the `items` table and the `requests` log |
| `api` | `5000` | Flask: GET / POST / PUT / DELETE on items, logs every call into `requests`; the PC web UI |
| `phone` | `8080` | nginx: the phone remote; passes taps to the API with each phone's address and name |
| `pinglog` | (host network) | Writes every ping the VM receives into `requests` as method **PING** |

There is **no Grafana** in it: that's Part C. Every file is listed in the
[Appendix](#appendix-whats-inside-the-prebuilt-mobile-app) for anyone who wants to read or change it.

## B1. Check the VM

```bash
ping -c 3 google.com        # internet, needed to download the images
docker --version
docker compose version
sudo ss -tlnp | grep -E ':(3000|5000|5432|8080) '     # no output = all four are free (3000 is for Grafana, Part C)
```

| Result | Fix |
|---|---|
| `ping` fails | Fix the VM's network first (A2) |
| `docker: command not found` | Install Docker (A2) |
| `permission denied ... docker.sock` | `exit` and log in again, so the docker group applies |
| A line for port 3000, 5000, 5432 or 8080 | Something already uses it. `docker ps` shows what. Stop it, or change the **left** port number in `docker-compose.yml` |

## B2. Copy it to the VM

From **PowerShell on the PC** (not inside the VM), using the VM's NAT address (`ip -br a` on the VM):

```powershell
cd C:\Users\Administrator\Documents\GitHub\CloudPlus_Documentation\ddos_lab_files
scp .\inventory-lab.tar.gz rivan@<nat-ip>:~
```

Type `yes` the first time, then the VM's password (nothing shows while you type). *Connection
refused* means the VM has no SSH server: on the VM, `sudo apt install -y openssh-server`, then try
again.

On the VM:

```bash
cd ~ && tar xzf inventory-lab.tar.gz
ls ~/inventory-lab      # app  db  docker-compose.yml  loadtest.sh  phone  pinglog
```

## B3. Start it and test it

```bash
cd ~/inventory-lab
docker compose up -d --build
docker compose ps
```

The first run downloads and builds the images (a few minutes). `db` must show **healthy**; `api`,
`phone` and `pinglog` **running**. If one keeps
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

## B4. Bring in the phones

1. Phones join the Wi-Fi **`Grafana-m`** (stay connected when it says *No internet*; mobile data
   off).
2. Open **`http://10.m.1.150:8080`**, type a name, and tap GET / POST / PUT / DELETE.
3. **Ping** the VM from a phone: any free ping app works (search *ping* in the app store), target
   `10.m.1.150`.
4. On the VM, see them land in the database:

   ```bash
   docker compose exec db psql -U lab -d inventory -c \
     "SELECT method, COALESCE(NULLIF(client_name,''), client_ip) AS caller, count(*) FROM requests GROUP BY 1, 2 ORDER BY 1;"
   ```

The PC's own web UI is at `http://<nat-ip>:5000` (add, edit, delete items).

> **Talk point:** the phones never touch the database. Taps go nginx → API → SQL; pings go to the
> VM's network, where the ping logger writes them down. Two different paths, one table. Part C
> turns that table into a dashboard.

**Checkpoint 1:** the query lists the phones' `GET`/`POST`/`PUT`/`DELETE` calls **and** `PING` rows.

---

# Part C. Grafana from scratch

Grafana is a dashboard tool: it runs SQL against a database on a timer and draws the results.
Here it reads the `requests` and `items` tables the mobile app fills.

## C1. Add Grafana to the stack

```bash
cd ~/inventory-lab
nano docker-compose.yml
```

Add the `grafana:` block under `services:`, just above the `volumes:` line (two spaces in front of `grafana:`),
and add `grafana-data:` under `volumes:` next to `dbdata:`. The end of the file looks like this:

```yaml
  grafana:
    image: grafana/grafana:11.3.0
    ports:
      - "3000:3000"
    volumes:
      - grafana-data:/var/lib/grafana
    depends_on:
      db:
        condition: service_healthy
    restart: unless-stopped


volumes:
  dbdata:
  grafana-data:
```

| Line | Why |
|---|---|
| `image: grafana/grafana:11.3.0` | The official Grafana image, a fixed version so every PC looks the same |
| `ports: "3000:3000"` | Grafana's web page, from the PC and the phones |
| `grafana-data:/var/lib/grafana` | Keeps your data source and dashboards when the container restarts |
| `depends_on: db` | Starts Grafana after the database is ready |

Start it:

```bash
docker compose up -d grafana
docker compose ps          # grafana: running
```

## C2. First sign-in

1. Open **`http://<nat-ip>:3000`** on the PC (phones: `http://10.m.1.150:3000`).
2. Sign in as **`admin`** / **`admin`**.
3. Grafana asks for a new password: **`C1sc0123`**.

## C3. Connect the database

**Connections → Data sources → Add data source → PostgreSQL**, then:

| Field | Value |
|---|---|
| Name | `Inventory DB` (tick **Default**) |
| Host URL | **`db:5432`** |
| Database name | `inventory` |
| Username / Password | `lab` / `labpass` |
| TLS/SSL Mode | `disable` |
| Version (PostgreSQL details) | the highest offered (`15+`) |

**Save & test** must say *Database Connection OK*.

> **Why `db` and not `localhost`?** Inside the Grafana container, `localhost` is Grafana itself.
> Docker Compose puts the services on one private network where each is reachable by its service
> name, so the database is `db`.

## C4. Create the dashboard

1. **Dashboards → New → New dashboard → Add visualization**, pick **Inventory DB**.
2. Top right: time range **Last 15 minutes**, refresh **5s**.
3. For each panel below:
   - In the query editor switch **Builder** to **Code**, paste the SQL, set **Format**, click
     **Run query**.
   - Top right of the panel editor, pick the **Visualization**.
   - Right side: **Title**, and any unit or threshold listed.
   - **Back to dashboard**, then **Add → Visualization** for the next one.
4. **Save dashboard**: title **`Lab Inventory`**, folder **New folder → `Lab`**.

| # | Title | Visualization | Format |
|---|---|---|---|
| 1 | Items | Stat | Table |
| 2 | Total quantity | Stat | Table |
| 3 | Requests / sec (last 1 min) | Stat | Table |
| 4 | Rejected (429) last 1 min | Stat | Table |
| 5 | Requests per second by method | Time series | Time series |
| 6 | Response time (ms, avg & p95 per 5s) | Time series | Time series |
| 7 | Quantity by category | Bar chart | Table |
| 8 | Top callers (last 5 min) | Table | Table |
| 9 | All items | Table | Table |

**1. Items** (Stat, Format *Table*)

```sql
SELECT count(*) AS items FROM items
```

**2. Total quantity** (Stat, Format *Table*)

```sql
SELECT COALESCE(sum(quantity), 0) AS quantity FROM items
```

**3. Requests / sec (last 1 min)** (Stat, Format *Table*)

```sql
SELECT count(*)::float / 60 AS rps
FROM requests
WHERE ts > now() - interval '1 minute'
```

**Standard options → Unit:** *requests/sec (rps)*. **Thresholds:** green base, `20` orange, `50` red.

**4. Rejected (429) last 1 min** (Stat, Format *Table*)

```sql
SELECT count(*) AS rejected
FROM requests
WHERE status = 429 AND ts > now() - interval '1 minute'
```

**Thresholds:** green base, `1` red (any rejection turns it red).

**5. Requests per second by method** (Time series, Format *Time series*)

```sql
SELECT date_trunc('second', ts) AS time, method AS metric, count(*) AS value
FROM requests
WHERE $__timeFilter(ts)
GROUP BY 1, 2
ORDER BY 1
```

**Unit:** *requests/sec (rps)*. **Graph styles → Fill opacity** `20`, **Stack series** *Normal*. One line per method, PING included.

**6. Response time (ms, avg & p95 per 5s)** (Time series, Format *Time series*)

```sql
SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'avg' AS metric, avg(duration_ms) AS value
FROM requests
WHERE $__timeFilter(ts) AND method <> 'PING'
GROUP BY 1
UNION ALL
SELECT to_timestamp(floor(extract(epoch from ts) / 5) * 5) AS time, 'p95' AS metric,
       percentile_cont(0.95) WITHIN GROUP (ORDER BY duration_ms) AS value
FROM requests
WHERE $__timeFilter(ts) AND method <> 'PING'
GROUP BY 1
ORDER BY 1
```

**Unit:** *milliseconds (ms)*. Pings are left out: they have no response time.

**7. Quantity by category** (Bar chart, Format *Table*)

```sql
SELECT category, sum(quantity) AS quantity
FROM items
GROUP BY category
ORDER BY category
```

**8. Top callers (last 5 min)** (Table, Format *Table*)

```sql
SELECT COALESCE(NULLIF(client_name, ''), client_ip) AS caller,
       count(*) AS requests,
       sum((status >= 400)::int) AS errors
FROM requests
WHERE ts > now() - interval '5 minutes'
GROUP BY 1
ORDER BY requests DESC
LIMIT 15
```

Phones show by the name they typed; pings by the phone's address.

**9. All items** (Table, Format *Table*)

```sql
SELECT id, name, category, quantity, created_at
FROM items
ORDER BY id DESC
```

> `$__timeFilter(ts)` is a Grafana macro: Grafana replaces it with the time range at the top right.
> `metric` and `value` columns with Format *Time series* give one line per `metric` (per method).

Drag the panels into rows: the four Stat panels across the top, the two time series below, then the
bar chart and Top callers, and All items across the bottom. **Save** again.

**Your turn: build one without a recipe.** Add a **Pie chart** titled `Items per category`:

```sql
SELECT category, count(*) AS items FROM items GROUP BY category ORDER BY category
```

## C5. Watch it move

1. **PC UI** (`http://<nat-ip>:5000`) side by side with the dashboard: **Add** `Firewall`,
   `network`, `5`. Within 5 s **Items** +1, **Total quantity** +5, the *network* bar grows and the
   row appears.
2. **Phones** tap GET / POST / PUT / DELETE: the method lines move and their names show in **Top
   callers**.
3. **Phones ping** `10.m.1.150`: a **PING** line appears.

> **Optional:** **Share → Export → Save to file** keeps a copy of the dashboard as JSON;
> **Dashboards → New → Import** brings it back on another Grafana.

**Checkpoint 2:** taps and pings from the phones show on the dashboard within 5 s, by name for taps.

---

# Part D. The demo: normal traffic, the flood, the defence

The HTTP flood uses `loadtest.sh` (in the prebuilt folder; it uses Apache Bench). Install Apache
Bench once:

```bash
sudo apt-get install -y apache2-utils
```

Keep the dashboard on screen (time range **Last 15 minutes**, refresh **5s**).

## D1. Normal traffic

Phones on `Grafana-m` tap the phone remote and ping `10.m.1.150` for a minute. Every method,
including **PING**, has its own line; **Top callers** lists the phone names, and each phone's own
address for its pings.

## D2. HTTP flood (protection off)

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

## D3. Ping flood (protection off)

On the VM (flood ping needs `sudo`):

```bash
sudo ping -f -c 5000 10.m.1.150
```

The **PING** line jumps. The phones' pings still get answered, but the dashboard shows how much of
the traffic is now flood.

> **Talk point:** `ping -f` sends pings as fast as replies come back. A real ICMP flood comes from
> many machines at once, at a server that never agreed to it. Here it's your own lab VM, so it's a
> measurement.

## D4. The defences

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

> Each phone has its own address, so both limits apply **per phone**: the flooder gets 429s and
> lost pings while the other phones carry on. Ask what happens when many users share one address
> (an office behind NAT): a per-address limit then blocks real users too, which is why real systems
> also limit per user or per API key.

## D5. Reset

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
| Restart Grafana | `docker compose restart grafana` |
| Open the database shell | `docker compose exec db psql -U lab -d inventory` |
| Clear the traffic log | `docker compose exec db psql -U lab -d inventory -c "TRUNCATE requests;"` |
| Delete everything, data included (re-runs `init.sql`) | `docker compose down -v` |

## Checklist

| # | Check | How |
|---|---|---|
| 1 | AP Wi-Fi up | `python autowifi.py` ran without errors; `Grafana-m` shows on a phone |
| 2 | VM addresses | `ip -br a`: Bridged adapter `10.m.1.150`, NAT adapter an address |
| 3 | Prebuilt app up | `docker compose ps`: `db` healthy; `api`, `phone`, `pinglog` running |
| 3b | Grafana up (Part C) | `grafana` running; **Inventory DB → Save & test** OK |
| 4 | API logs requests | `curl -s localhost:5000/api/items`; a new row in `requests` |
| 5 | Ping logger works | `ping -c 5 10.m.1.150`; `PING` rows in `requests` |
| 6 | Phone on the Wi-Fi reaches the app | Phone on `Grafana-m` has an address; `http://10.m.1.150:8080` opens |
| 7 | Grafana follows | taps and pings show within 5 s |
| 8 | Floods visible | `loadtest.sh` and `ping -f` raise the graphs |
| 9 | Defences work | nginx limit → 429s rise; firewall limit → PING line drops |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Phone can't open `http://10.m.1.150:8080` | Phone not on `Grafana-m`, or it left for mobile data | Join `Grafana-m`, keep it connected, mobile data off |
| Phone: **`ERR_CONNECTION_REFUSED`** | The phone reached the VM, but the lab isn't running | On the VM: `cd ~/inventory-lab && docker compose up -d`; if the folder doesn't exist, build it (Part B) |
| Phone: page **times out** | The phone can't reach the VM | Phone's *Wi-Fi details* must show an address; the classroom network must route it to `10.m.1.x` (ask the core switch admin); VM firewall: `sudo ufw status` |
| Phone gets no address, or `169.254.x.x` | The AP hands out no addresses, and nothing on the classroom network answered | DHCP for the AP's network comes from the classroom network: ask the core switch admin |
| No `Grafana-m` Wi-Fi | Script didn't run, radios still scanning, or the AP rebooted (the config isn't saved) | Wait 30 s; run `python autowifi.py` again; `write memory` once it's right |
| `autowifi.py`: *TCP connection to device failed* / timeout | The PC can't reach `10.m.10.3` | `ping 10.m.10.3`; AP booted; telnet enabled on the AP; right `"monitor"` number |
| `autowifi.py`: *Login failed* / authentication error | Wrong `password` / `secret` in the JSON | `password` = what you type at the telnet `Password:` (if the AP asks only for a password, `username` is ignored); `secret` = what `enable` asks for |
| `autowifi.py`: *WinError 10053 … connection was aborted*, `session.log` empty | All the AP's telnet lines are busy (your own telnet window, or earlier runs still hanging) | Close every telnet window to the AP; on the AP `show users`, `clear line vty 0` … `4` (or wait ~10 min); run the script again |
| Need to see what the script and the AP said | | Add `"session_log": "session.log"` to `aironetInfo`, run again, read `session.log` |
| `autowifi.py`: `% Invalid input` in the output | A value in the JSON is off (e.g. `key-man`, `encr-mod`, `vlan`) | Compare with `python autowifi.py --dry-run` and A1.2 |
| `ModuleNotFoundError: netmiko` | netmiko not installed | `pip install netmiko` |
| Console commands fail with `% Invalid input` and the prompt says `Switch#` | The console cable is in the switch, not the AP | Undo (`hostname Switch`, don't save), move the cable to the AP's CONSOLE port |
| `show cdp neighbors` shows `AIR-CAP…` | Lightweight AP: needs a Wireless LAN Controller | Use an autonomous (`AIR-SAP…`) AP |
| `docker compose up` stops at *pull access denied* or *timeout* | No internet on the VM | `ping -c 3 google.com`; Network Adapter 2 must be NAT |
| *port is already allocated* | Port 3000, 5000, 5432 or 8080 in use | `docker ps`, or change the left port in `docker-compose.yml` |
| `pinglog` keeps restarting / no PING rows | It can't reach the database, or no NET_RAW | `docker compose logs pinglog`; check `network_mode: host`, `cap_add: NET_RAW` and the `127.0.0.1:5432:5432` line |
| Pings answered but not on the dashboard | Time range too narrow, or the firewall limit is still on | **Last 15 minutes**; `sudo iptables -L INPUT -n` and remove the rule (D5) |
| Phone page loads but buttons show *failed* | nginx can't reach the API | `docker compose logs phone`; check `proxy_pass http://api:5000` |
| `api` keeps restarting | A typo in `app.py` | `docker compose logs api` shows the Python error and line |
| UI shows nothing, `/api/items` returns 500 | Tables missing: `init.sql` only runs on an empty volume | Fix `db/init.sql`, then `docker compose down -v && docker compose up -d` (deletes data) |
| Grafana panels say *No data* | Data source can't reach the DB, wrong Format, or time range too narrow | Inventory DB → **Save & test** (Host **`db:5432`**, not `localhost`); Format *Time series* for time series panels; **Last 15 minutes** |
| Data source test: *connection refused* / *no such host* | Host typed as `localhost:5432`, or Grafana isn't in the same `docker-compose.yml` | Host `db:5432`; Grafana must be added in `~/inventory-lab/docker-compose.yml` (C1) |
| `docker compose up -d grafana`: *no such service* | The `grafana:` block isn't under `services:`, or its indentation is off | Two spaces before `grafana:`, four before its keys; it goes above `volumes:` |
| 429s never appear in D4 | `limit_req` still commented, or phone not restarted | Remove the `#`, then `docker compose restart phone` |
| `ping -f` says *Operation not permitted* | Flood ping needs root | `sudo ping -f …` |
| Grafana login fails | First sign-in is `admin` / `admin`; after that the password you set. An old `grafana-data` volume keeps an old password | `docker compose exec grafana grafana cli admin reset-admin-password C1sc0123` |

---

# Appendix. What's inside the prebuilt mobile app

Everything in `inventory-lab.tar.gz`, for reading, changing, or rebuilding it by hand.

## The folder and the stack

```bash
mkdir -p ~/inventory-lab/{db,app/static,phone/html,pinglog}
cd ~/inventory-lab
```

The folder holds these files:

```
inventory-lab/
├── docker-compose.yml                              runs db, api, phone, pinglog (+ grafana in Part C)
├── loadtest.sh                                     the HTTP flood (Part D)
├── db/init.sql                                     items + requests tables
├── app/
│   ├── Dockerfile                                  builds the API image
│   ├── requirements.txt                            Python packages
│   ├── app.py                                      GET / POST / PUT / DELETE + request log
│   └── static/index.html                           the PC web UI
├── phone/
│   ├── default.conf                                nginx :8080, forwards /api/ to the API
│   └── html/index.html                             the phone remote
└── pinglog/
    ├── Dockerfile                                  builds the ping logger
    └── pinglog.py                                  writes every ping into the requests table
```

Create every file with `nano <path>`, paste, then **Ctrl+O**, **Enter**, **Ctrl+X**. Run all `nano`
commands from `~/inventory-lab`.

### `docker-compose.yml`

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


volumes:
  dbdata:
```

The database is published on `127.0.0.1` only: the ping logger, which runs on the VM's own network,
writes to it there, and nothing outside the VM can reach it. Phones use nginx on **8080**; the API's
port 5000 is for testing and the PC UI. Grafana (Part C) will use **3000**.

### `db/init.sql`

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

## The API: GET, POST, PUT, DELETE + request log (Flask)

### `app/requirements.txt`

```bash
nano app/requirements.txt
```

```text
flask==3.0.3
psycopg[binary]==3.2.3
gunicorn==23.0.0
```

### `app/Dockerfile`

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

### `app/app.py`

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

## The PC web UI: `app/static/index.html`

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

## The phone remote (port 8080)

nginx serves a phone-friendly page on **port 8080** and forwards its `/api/` calls to the Flask
API, adding the caller's address (`X-Real-IP`) and `X-Source: phone`. Phones type a name on the
page, which tags their rows in Grafana. The `limit_req` line is the HTTP defence, off for now and
turned on in Part D.

### `phone/default.conf`

```bash
nano phone/default.conf
```

```nginx
# Phone page on port 8080. nginx serves the page and passes /api/ calls to the Flask API.
# Each phone's address goes to the API in X-Real-IP, so Grafana can tell the phones apart.

# DDoS protection (Part D4): at most 5 requests per second from each address.
limit_req_zone $binary_remote_addr zone=perip:10m rate=5r/s;
limit_req_status 429;

server {
    listen 8080;
    root /usr/share/nginx/html;
    index index.html;

    location /api/ {
        # limit_req zone=perip burst=10 nodelay;     # Part D4: remove the # to turn protection on
        proxy_pass http://api:5000;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Source  phone;
    }
}
```

### `phone/html/index.html`

Four big buttons: GET, POST, PUT, DELETE. POST adds a random item; PUT and DELETE pick a real item
first, so they always act on something. Every tap is one API call that shows on the dashboard.
**BURST ×10** sends 10 GETs at once, so any phone can trip the rate limit in Part D4. The page keeps
a log of the last 30 responses with their status code (2xx green, 429 orange) and counts sent / OK /
429 limited. The name is saved on the phone, so it stays the same line in Grafana.

```bash
nano phone/html/index.html
```

```html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta name="theme-color" content="#0b1120">
  <title>Lab Remote</title>
  <style>
    /* No web fonts or CDNs: the phones may be on lab Wi-Fi with no internet. */
    :root {
      --bg: #0b1120; --panel: #131c31; --line: #23304d; --text: #e6ecf7; --muted: #8a99b8;
      --get: #3b82f6; --post: #22c55e; --put: #f59e0b; --delete: #ef4444; --burst: #a855f7;
      --ok: #22c55e; --warn: #f59e0b; --bad: #ef4444;
      --mono: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
    }
    * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
    html, body { margin: 0; background: var(--bg); color: var(--text); }
    body {
      font: 16px/1.4 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
      padding: max(1rem, env(safe-area-inset-top)) 1rem max(1rem, env(safe-area-inset-bottom));
      max-width: 30rem; margin: 0 auto;
    }

    header { display: flex; align-items: center; justify-content: space-between; gap: .75rem; margin-bottom: 1rem; }
    h1 { font-size: 1.25rem; margin: 0; letter-spacing: -.01em; }
    .sub { color: var(--muted); font-size: .8rem; margin-top: .1rem; }
    .conn { display: inline-flex; align-items: center; gap: .4rem; font-size: .75rem; color: var(--muted);
            border: 1px solid var(--line); border-radius: 999px; padding: .3rem .65rem; white-space: nowrap; }
    .dot { width: .5rem; height: .5rem; border-radius: 50%; background: var(--muted); }
    .conn.up .dot { background: var(--ok); box-shadow: 0 0 0 3px rgb(34 197 94 / .2); }
    .conn.down .dot { background: var(--bad); }

    label { display: block; font-size: .8rem; color: var(--muted); margin-bottom: .35rem; }
    input {
      width: 100%; font: inherit; color: var(--text); background: var(--panel);
      border: 1px solid var(--line); border-radius: .75rem; padding: .8rem .9rem; outline: none;
    }
    input:focus { border-color: var(--get); }
    .name-hint { font-size: .75rem; color: var(--muted); margin: .35rem 0 1.1rem; }

    .grid { display: grid; grid-template-columns: 1fr 1fr; gap: .65rem; }
    button {
      position: relative; font: inherit; color: #fff; border: 0; border-radius: 1rem; cursor: pointer;
      padding: 1rem .75rem; min-height: 5.25rem; text-align: left;
      display: flex; flex-direction: column; justify-content: space-between;
      transition: transform .08s ease, filter .15s ease;
    }
    button:active { transform: scale(.96); filter: brightness(1.15); }
    button .verb { font-family: var(--mono); font-weight: 800; font-size: 1.15rem; letter-spacing: .02em; }
    button .what { font-size: .8rem; opacity: .85; }
    .get { background: var(--get); } .post { background: var(--post); }
    .put { background: var(--put); } .delete { background: var(--delete); }
    .burst { grid-column: 1 / -1; min-height: 3.6rem; flex-direction: row; align-items: center;
             background: transparent; border: 1.5px dashed var(--burst); color: #e9d5ff; }
    .burst .verb { font-size: 1rem; }
    button.busy::after {
      content: ""; position: absolute; top: .8rem; right: .8rem; width: .9rem; height: .9rem;
      border: 2px solid rgb(255 255 255 / .35); border-top-color: #fff; border-radius: 50%;
      animation: spin .6s linear infinite;
    }
    @keyframes spin { to { transform: rotate(360deg); } }

    .stats { display: grid; grid-template-columns: repeat(4, 1fr); gap: .5rem; margin: 1rem 0; }
    .stat { background: var(--panel); border: 1px solid var(--line); border-radius: .75rem; padding: .55rem .6rem; }
    .stat b { display: block; font-family: var(--mono); font-size: 1.1rem; }
    .stat span { font-size: .7rem; color: var(--muted); }
    .stat.limited b { color: var(--warn); }

    .panel { background: var(--panel); border: 1px solid var(--line); border-radius: 1rem; overflow: hidden; }
    .panel h2 { font-size: .75rem; font-weight: 600; color: var(--muted); text-transform: uppercase;
                letter-spacing: .06em; margin: 0; padding: .7rem .9rem; border-bottom: 1px solid var(--line);
                display: flex; justify-content: space-between; }
    .panel h2 button { all: unset; cursor: pointer; color: var(--muted); text-transform: none; letter-spacing: 0; }
    #log { list-style: none; margin: 0; padding: 0; max-height: 18rem; overflow-y: auto; }
    #log li { display: grid; grid-template-columns: 4.2rem 1fr auto; gap: .5rem; align-items: center;
              padding: .55rem .9rem; border-bottom: 1px solid var(--line); font-size: .85rem; }
    #log li:last-child { border-bottom: 0; }
    #log .m { font-family: var(--mono); font-weight: 700; font-size: .8rem; }
    #log .m.GET { color: var(--get); } #log .m.POST { color: var(--post); }
    #log .m.PUT { color: var(--put); } #log .m.DELETE { color: var(--delete); }
    #log .detail { color: var(--muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    #log .res { font-family: var(--mono); font-size: .8rem; text-align: right; white-space: nowrap; }
    .code { display: inline-block; min-width: 2.4rem; text-align: center; padding: .05rem .35rem;
            border-radius: .35rem; font-weight: 700; margin-left: .35rem; }
    .c2 { background: rgb(34 197 94 / .15); color: var(--ok); }
    .c4 { background: rgb(245 158 11 / .15); color: var(--warn); }
    .c5, .cx { background: rgb(239 68 68 / .15); color: var(--bad); }
    #log li.empty { display: block; color: var(--muted); font-size: .85rem; padding: 1rem .9rem; animation: none; }
    @keyframes flash { from { background: rgb(255 255 255 / .06); } }
    #log li:first-child { animation: flash .6s ease-out; }

    @media (prefers-reduced-motion: reduce) { * { animation: none !important; transition: none !important; } }
  </style>
</head>
<body>
  <header>
    <div>
      <h1>Lab Remote</h1>
      <div class="sub">Inventory API · watch it live in Grafana</div>
    </div>
    <div class="conn" id="conn"><span class="dot"></span><span id="connText">not tested</span></div>
  </header>

  <label for="who">Your name</label>
  <input id="who" placeholder="e.g. Juan's phone" maxlength="20" autocomplete="nickname">
  <div class="name-hint">Labels your requests in Grafana. Saved on this phone.</div>

  <div class="grid">
    <button class="get"    data-action="list"><span class="verb">GET</span><span class="what">List items</span></button>
    <button class="post"   data-action="add"><span class="verb">POST</span><span class="what">Add a random item</span></button>
    <button class="put"    data-action="edit"><span class="verb">PUT</span><span class="what">Change a quantity</span></button>
    <button class="delete" data-action="remove"><span class="verb">DELETE</span><span class="what">Remove an item</span></button>
    <button class="burst"  data-action="burst"><span class="verb">BURST ×10</span><span class="what">&nbsp;· 10 GETs at once, to test the rate limit</span></button>
  </div>

  <div class="stats">
    <div class="stat"><b id="sTotal">0</b><span>sent</span></div>
    <div class="stat"><b id="sOk">0</b><span>OK</span></div>
    <div class="stat limited"><b id="sLimited">0</b><span>429 limited</span></div>
    <div class="stat"><b id="sMs">–</b><span>last ms</span></div>
  </div>

  <section class="panel">
    <h2><span>Responses</span><button id="clear" type="button">Clear</button></h2>
    <ul id="log"><li class="empty">Tap a button to send a request.</li></ul>
  </section>

  <script>
    const $ = (id) => document.getElementById(id);
    const who = $('who');
    const log = $('log');
    const stats = { total: 0, ok: 0, limited: 0 };
    const categories = ['network', 'compute', 'storage', 'other'];
    const rand = (list) => list[Math.floor(Math.random() * list.length)];
    const MAX_ROWS = 30;

    // Keep the name between visits, so a phone stays the same line in Grafana.
    who.value = localStorage.getItem('labRemoteName') || '';
    who.addEventListener('input', () => localStorage.setItem('labRemoteName', who.value.trim()));

    // The name box tags every request (X-Client-Name) so the instructor can see who sent what.
    function headers() {
      const h = { 'Content-Type': 'application/json' };
      const name = who.value.trim();
      if (name) h['X-Client-Name'] = name;
      return h;
    }

    function setConn(up) {
      $('conn').className = 'conn ' + (up ? 'up' : 'down');
      $('connText').textContent = up ? 'connected' : 'no connection';
    }

    function render() {
      $('sTotal').textContent = stats.total;
      $('sOk').textContent = stats.ok;
      $('sLimited').textContent = stats.limited;
    }

    function summarize(method, status, text) {
      if (status === 429) return 'Too many requests: rate limited';
      let data;
      try { data = JSON.parse(text); } catch { return text.slice(0, 80) || '(empty)'; }
      if (Array.isArray(data)) return `${data.length} item${data.length === 1 ? '' : 's'}`;
      if (data && data.error) return data.error;
      if (data && data.name) return `${data.name} · ${data.category ?? ''} · qty ${data.quantity ?? ''}`;
      return JSON.stringify(data).slice(0, 80);
    }

    function addRow(method, path, status, ms, detail) {
      const empty = log.querySelector('.empty');
      if (empty) empty.remove();
      const cls = status === 0 ? 'cx' : 'c' + String(status)[0];
      const li = document.createElement('li');
      li.innerHTML = `<span class="m ${method}"></span><span class="detail"></span>` +
                     `<span class="res">${ms} ms<span class="code ${cls}">${status || 'ERR'}</span></span>`;
      li.querySelector('.m').textContent = method;
      li.querySelector('.detail').textContent = `${path} · ${detail}`;
      log.prepend(li);
      while (log.children.length > MAX_ROWS) log.lastElementChild.remove();
    }

    async function call(method, path, body) {
      const opts = { method, headers: headers() };
      if (body !== undefined) opts.body = JSON.stringify(body);
      const t0 = performance.now();
      stats.total++;
      try {
        const res = await fetch(path, opts);
        const text = await res.text();
        const ms = Math.round(performance.now() - t0);
        if (res.ok) stats.ok++;
        if (res.status === 429) stats.limited++;
        $('sMs').textContent = ms;
        setConn(true);
        addRow(method, path, res.status, ms, summarize(method, res.status, text));
        return { res, text };
      } catch (e) {
        setConn(false);
        addRow(method, path, 0, Math.round(performance.now() - t0), 'failed: ' + e.message);
      } finally {
        render();
      }
    }

    // Pick a random existing item id, so PUT and DELETE act on something real.
    async function anyId() {
      const r = await call('GET', '/api/items');
      if (!r || !r.res.ok) return undefined;
      const items = JSON.parse(r.text);
      return items.length ? rand(items).id : null;
    }

    const actions = {
      list: () => call('GET', '/api/items'),
      add: () => call('POST', '/api/items', {
        name: 'Item ' + Math.floor(Math.random() * 1000),
        category: rand(categories),
        quantity: 1 + Math.floor(Math.random() * 9),
      }),
      async edit() {
        const id = await anyId();
        if (id === undefined) return;
        if (id === null) return actions.add();
        return call('PUT', `/api/items/${id}`, { quantity: Math.floor(Math.random() * 20) });
      },
      async remove() {
        const id = await anyId();
        if (id === undefined) return;
        if (id === null) return addRow('DELETE', '/api/items', 0, 0, 'nothing to delete, add one first');
        return call('DELETE', `/api/items/${id}`);
      },
      burst: () => Promise.all(Array.from({ length: 10 }, () => call('GET', '/api/items'))),
    };

    document.querySelectorAll('[data-action]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (navigator.vibrate) navigator.vibrate(15);
        btn.classList.add('busy');
        try { await actions[btn.dataset.action](); } finally { btn.classList.remove('busy'); }
      });
    });

    $('clear').addEventListener('click', () => {
      stats.total = stats.ok = stats.limited = 0;
      $('sMs').textContent = '–';
      render();
      log.innerHTML = '<li class="empty">Tap a button to send a request.</li>';
    });
  </script>
</body>
</html>
```

---

## The ping logger

A ping never reaches the app, so without this it would never show in Grafana. The ping logger
listens on the VM's network for **ICMP echo requests** (pings) and writes one row per ping into the
same `requests` table, with method **PING**. The VM still answers every ping as usual. During a
ping flood it writes at most 2,000 rows a second, so the database keeps up.

### `pinglog/pinglog.py`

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

### `pinglog/Dockerfile`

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

## The HTTP flood script: `loadtest.sh`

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
echo "With the rate limit on (phone/default.conf, Part D4), 'Rejected (429)' rises instead."
```
