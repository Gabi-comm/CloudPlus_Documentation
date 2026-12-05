# Classroom network setup (instructor laptop)

This is the one-time network prep for the instructor laptop (`WINHACKER-82`) before a class,
and the scan to confirm everything the lab needs is reachable. Students still follow
[conf.md](conf.md) on their own PCs; this guide is about the laptop you teach from and the
shared network that ties every VM together.

> The values below are the ones already set on this laptop. If you move to another laptop,
> read your own with the scan in Part 4 and substitute.

---

## 1. At a glance

| Item | Value on this laptop | Notes |
|---|---|---|
| Wired adapter name | **TUNAY** (Intel I219-LM) | the "Tunay na LAN" the VMs bridge to |
| Wired IP | **10.12.1.10/24** | this laptop is monitor **m = 12** |
| Wired gateway | 10.12.1.4 | the classroom router |
| Wired DNS | 127.0.0.1 | the laptop's own Windows DNS Server; keep it (Part 2) |
| Wi-Fi adapter | **WIFI** (Realtek) | 192.168.1.5/24, gateway 192.168.1.1 — the internet uplink |
| VMware bridge (VMnet0) | must be pinned to **TUNAY** | Part 3 |
| Student VM (PC m) | `10.m.1.50` | e.g. PC 12 → 10.12.1.50 |
| Phone page on a VM | `http://10.m.1.50:8080` | [grafana_lab.md](grafana_lab.md) |

```
                         Wi-Fi 192.168.1.5  ── router 192.168.1.1 ── Internet
                        /
  Instructor laptop (WINHACKER-82)
                        \
   TUNAY 10.12.1.10 ───── Tunay na LAN switch ── router 10.12.1.4
                               │   │   │
                        PC1    PC2  ...  PCm   (each runs an Ubuntu VM at 10.m.1.50)
```

Two separate networks on purpose: **Wi-Fi** carries the internet, **TUNAY / Tunay na LAN**
carries the lab (laptop ↔ every student VM). Windows keeps both: the `10.0.0.0/8` route sends
all `10.x` traffic out TUNAY, and everything else goes out Wi-Fi.

---

## 2. Wired DNS: keep `127.0.0.1` (don't change it)

TUNAY's DNS is `127.0.0.1` **on purpose**. This laptop runs the **Windows DNS Server** service,
which answers on port 53 on every adapter (`127.0.0.1`, `10.12.1.10`, `192.168.1.5`, the VMnets).
Pointing the adapter at itself makes the laptop use its own DNS server. Leave it alone.

Check that it's working:

```powershell
Get-Service DNS                                        # Status: Running
Resolve-DnsName github.com -Server 127.0.0.1 -Type A   # returns an address
```

If the DNS service is ever stopped or removed, `127.0.0.1` stops working. Start the service again
(`Start-Service DNS`) rather than changing the adapter.

Also leave the IP (`10.12.1.10`), prefix (`/24`) and gateway (`10.12.1.4`) as they are. They are set
statically and the `10.0.0.0/8` route to the classroom LAN is already persistent.

> Keeping the IP: this laptop is **m = 12**, so if you ever run a demo VM on it, use `10.12.1.50`,
> matching the student pattern.

---

## 3. Pin the VMware bridge to TUNAY (once)

VMware's bridged network (VMnet0) is set to **Automatic**, which can attach to Wi-Fi or a virtual
adapter instead of the wired LAN. Pin it so bridged VMs always land on Tunay na LAN:

1. Open **VMware Workstation → Edit → Virtual Network Editor**.
2. Click **Change Settings** (approve the admin prompt).
3. Select **VMnet0** (Bridged).
4. Set **Bridged to:** **Intel(R) Ethernet Connection (14) I219-LM** (the TUNAY adapter) — not
   *Automatic*, not the Realtek Wi-Fi, not any VMware adapter.
5. **Apply → OK**.

Do this on every student PC too (it's already in [conf.md Part 0](conf.md#0-instructor-prep-the-day-before)).

---

## 4. Scan the network (before class)

Run this on the laptop to confirm the lab network is healthy. It checks both adapters, the routes,
the firewall, the VMware services, and reachability of the classroom router and any VMs already up.

Save it as `scan-network.ps1` and run it in PowerShell (see the file in this folder), or paste the
core checks:

```powershell
# Adapters and IPs
Get-NetAdapter | Where Status -eq 'Up' | Format-Table Name,InterfaceDescription,LinkSpeed -Auto
Get-NetIPAddress -AddressFamily IPv4 | Where InterfaceAlias -in 'TUNAY','WIFI' |
  Format-Table InterfaceAlias,IPAddress,PrefixLength -Auto

# Internet (out Wi-Fi) and DNS
Test-Connection 8.8.8.8 -Count 2
Resolve-DnsName github.com -Type A | Select -First 1 Name,IPAddress

# Classroom router and lab subnet
Test-Connection 10.12.1.4  -Count 2      # the router on Tunay na LAN
Test-Connection 10.12.1.50 -Count 1 -Quiet   # a VM, if one is up on this PC

# VMware services and the bridge target
Get-Service vmnetbridge,VMnetDHCP,'VMware NAT Service' | Format-Table Name,Status -Auto
```

| What you want to see | If not |
|---|---|
| TUNAY and WIFI both **Up** | plug in the wired cable / reconnect Wi-Fi |
| `8.8.8.8` replies, `github.com` resolves | check Wi-Fi; the scripts download from GitHub |
| `10.12.1.4` replies | the switch isn't set up or the cable isn't in it: see [switch_setup.md](switch_setup.md). VMs still get internet from their NAT adapter |
| vmnetbridge **Running** | restart VMware or the VMware services |

> **Firewall note:** Windows Firewall is currently **off** on this laptop (all profiles). That's
> why other PCs and phones can reach a VM or a forwarded port without adding rules. If you turn the
> firewall on, allow the lab ports you forward (Part 5).

---

## 5. Phones reaching the VMs

In [grafana_lab.md](grafana_lab.md) each VM serves a **phone page on port 8080**. How a phone
reaches it depends on where the phone is:

**A. Phone on the same network as the VM (recommended).**
If the VM is bridged to a network the phones are also on (the lab Wi-Fi, or the classroom LAN with
Wi-Fi bridged to it), the phone just opens `http://<vm-ip>:8080` — for example `http://10.12.1.50:8080`.
Nothing to configure. This is the setup these guides assume.

**B. Phone on Wi-Fi, VM on the wired 10.x LAN (fallback).**
Phones on the house Wi-Fi (`192.168.1.x`) have no route to `10.m.1.50`. The instructor laptop sits
on both networks, so it can forward a port from its Wi-Fi side to the VM:

```powershell
# Forward laptop's Wi-Fi :8080  ->  VM 10.12.1.50:8080  (run as Administrator)
netsh interface portproxy add v4tov4 `
  listenaddress=192.168.1.5 listenport=8080 `
  connectaddress=10.12.1.50 connectport=8080

netsh interface portproxy show all          # check it
```

Phones then open `http://192.168.1.5:8080` (the laptop's Wi-Fi IP). Remove it after class with:

```powershell
netsh interface portproxy delete v4tov4 listenaddress=192.168.1.5 listenport=8080
```

Forward Grafana the same way with `listenport=3000 connectport=3000` if you want phones to see the
dashboard too.

---

## 6. Daily checklist

| # | Check | How |
|---|---|---|
| 1 | Wired cable in, TUNAY up | `Get-NetAdapter TUNAY` |
| 2 | Internet + DNS | `Test-Connection 8.8.8.8`; `Resolve-DnsName github.com` |
| 3 | Classroom router reachable | `ping 10.12.1.4` |
| 4 | VMnet0 bridged to TUNAY | Virtual Network Editor |
| 5 | Each VM reachable | `ping 10.m.1.50` from the laptop |
| 6 | (If needed) phone portproxy added | `netsh interface portproxy show all` |
