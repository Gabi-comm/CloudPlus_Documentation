# Instructor guide (laptop on Wi-Fi only)

Your side of the class. The students follow [complete_setup.md](complete_setup.md) on their PCs;
this guide is what **you** do on the instructor laptop before and during class.

Your laptop is **not on the classroom LAN**. It's on the same **Wi-Fi** as the students' PCs and
the phones. It reaches each student's VM through that PC's Wi-Fi address, which VMware forwards to
the VM ([complete_setup.md Part 12](complete_setup.md#part-12-phones-and-instructor-access-vmware-port-forwarding-each-pc)).

```
        Catalyst 3560 (lab LAN 10.m.1.x, VM ↔ VM only)
          │       │        │
         PC 1    PC 2 …   PC 12     each PC: Wi-Fi + VM (Bridged 10.m.1.50, NAT for internet)
          │       │        │
          └───────┴────┬───┘
                 classroom Wi-Fi ── Internet
                  │          │
              phones    YOU (instructor laptop, Wi-Fi only)
                        opens  http://<pc-wifi-ip>:3000  (each student's Grafana)
                               http://<pc-wifi-ip>:8080  (each student's phone remote)
```

| | Value |
|---|---|
| Laptop | `WINHACKER-82`, Windows Server 2025 |
| Your Wi-Fi address | `192.168.1.5` today (`ipconfig` → Wi-Fi; it can change) |
| Student VM, from you | `http://<pc-wifi-ip>:8080` and `:3000` |
| Logins | VM `rivan` / `C1sc0123`; Grafana `admin` / `C1sc0123`; switch enable `C1sc0123` |

**Don't change** the laptop's network settings. Its wired adapter TUNAY (`10.12.1.10`, DNS
`127.0.0.1`, its own DNS server) isn't used in class; leave it as it is.

The two scripts below are in this folder and only read; they change nothing.

| Script | What it does |
|---|---|
| `wifi-test.ps1` | Checks that phones can reach other devices on this Wi-Fi |
| `find-lab-vms.ps1` | Finds every student VM on the Wi-Fi and prints its links |

---

## Before class

### 1. Test the Wi-Fi (5 minutes, the most important check)

Some Wi-Fi networks (schools, guest networks) block devices from talking to each other. If this
one does, phones can't reach any VM, whatever you set up on the PCs.

```powershell
cd C:\Users\Administrator\Documents\GitHub\CloudPlus_Documentation
powershell -ExecutionPolicy Bypass -File .\wifi-test.ps1
```

It prints an address like `http://192.168.1.5:8099`. Open it on a **phone on the same Wi-Fi**.

| Phone shows | Meaning |
|---|---|
| **Wi-Fi OK: this device reached the instructor laptop.** (and the laptop prints `reached by 192.168.1.x`) | Good: devices can reach each other |
| Loads forever / *can't reach this page* | The Wi-Fi isolates devices. Use another Wi-Fi without isolation (your own router, or a phone hotspot for a small class) for the PCs, the phones and the laptop |

Press **Ctrl+C** to stop it.

### 2. Configure the switch (once)

From this laptop, with the console cable: [complete_setup.md Part 1](complete_setup.md#part-1-the-switch-instructor-once)
(or [switch_setup.md](switch_setup.md)). Unplug the console cable afterwards. The laptop isn't
cabled to the switch.

### 3. Push the scripts to GitHub (once)

The VMs download the setup scripts from GitHub, so the two-adapter version must be pushed:

```powershell
cd C:\Users\Administrator\Documents\GitHub\Rivan-Management-Console
git add scripts/lab/rivan-configure.sh
git commit -m "rivan-configure: Bridged LAN + NAT internet adapters"
git push

cd ..\CloudPlus_Documentation
git add -A
git commit -m "Classroom setup: switch, two-adapter VMs, instructor guide"
git push
```

Check: `https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-configure.sh`
contains `NAT_IF`.

### 4. Prepare the PCs

On every PC, the day before ([complete_setup.md Part 4](complete_setup.md#part-4-vmware-on-each-pc)):
VMware's VMnet0 bridged to the **wired** adapter, VMnet8 left as NAT, the Ubuntu ISO in Downloads,
Wi-Fi connected.

Write each PC's **number** on its monitor. Two PCs with the same number fight over the same address.

---

## During setup: find the students' VMs

Once students have finished [complete_setup.md](complete_setup.md) Part 12 (port forwarding) and
started the Grafana lab, run on your laptop:

```powershell
powershell -ExecutionPolicy Bypass -File .\find-lab-vms.ps1
```

```
PC          WiFiIP          Phone                      Grafana                    Console
--          ------          -----                      -------                    -------
LAB-PC01    192.168.1.21    http://192.168.1.21:8080   http://192.168.1.21:3000   -
LAB-PC02    192.168.1.22    http://192.168.1.22:8080   http://192.168.1.22:3000   -
…
```

Copy the links into the roster below (or onto the board) so phones know where to go.

| PC | Student | PC Wi-Fi IP | Phone remote | Grafana |
|---|---|---|---|---|
| 1 | | | `http://_______:8080` | `http://_______:3000` |
| 2 | | | `http://_______:8080` | `http://_______:3000` |
| 3 | | | `http://_______:8080` | `http://_______:3000` |
| 4 | | | `http://_______:8080` | `http://_______:3000` |
| 5 | | | `http://_______:8080` | `http://_______:3000` |
| 6 | | | `http://_______:8080` | `http://_______:3000` |
| 7 | | | `http://_______:8080` | `http://_______:3000` |
| 8 | | | `http://_______:8080` | `http://_______:3000` |
| 9 | | | `http://_______:8080` | `http://_______:3000` |
| 10 | | | `http://_______:8080` | `http://_______:3000` |
| 11 | | | `http://_______:8080` | `http://_______:3000` |
| 12 | | | `http://_______:8080` | `http://_______:3000` |

| A PC is missing from the scan | Check on that PC |
|---|---|
| Opens on the PC itself at `http://<nat-ip>:8080`, not in the scan | VMware port forwarding (Part 12), or Windows Firewall on that PC |
| Doesn't open on the PC either | The Grafana lab isn't running: `docker compose ps` in `~/inventory-lab` |
| Was there, disappeared | The VM's NAT address changed: `ip -br a`, fix the two forwarding rules |
| The PC's Wi-Fi IP changed | It's from DHCP; run the scan again |

The scan also lists other devices that happen to answer on port 80 or 3000 (your own laptop shows
as *this laptop*). Only rows with a **Phone** link are lab VMs.

---

## Running the demo

Put one student's Grafana on the projector from your laptop: `http://<pc-wifi-ip>:3000`
(`admin` / `C1sc0123`) → **Dashboards → Lab → Lab Inventory**. Pick one PC as the **target**,
for example PC 1.

**1. Phones (normal traffic).** Everyone opens the target's phone remote
`http://<target-pc-wifi-ip>:8080`, types a name, and taps GET / POST / PUT / DELETE. The dashboard
shows each tap within 5 seconds; **Top callers** lists the names.

**2. Flood (protection off).** Several students run the load test from **their own VMs**, aimed at
the target's `10.m.1.50` over the switch:

```bash
cd ~/inventory-lab
bash loadtest.sh http://10.1.1.50:8080/api/items 3000 60     # target = PC 1
```

On the projector: *Requests / sec* turns red, *Response time* climbs, *Top callers* shows
`loadtest`, *Rejected (429)* stays 0. Phones feel the app slow down.

**3. Defend.** On the target VM:

```bash
cd ~/inventory-lab
nano phone/default.conf          # remove the # in front of  limit_req zone=perip burst=10 nodelay;
docker compose restart phone
```

Run the same flood again. *Rejected (429)* climbs, *Response time* stays flat, and the phones keep
working.

> **Talk point:** the flood still arrives; what changed is that nginx answers the excess with a
> cheap `429` before it reaches the app and the database. Real DDoS protection (CDNs, WAFs, cloud
> load balancers) applies the same idea further out, closer to the attacker.

> **Who counts as one caller for the rate limit?** The flood from other VMs comes over the
> switch with each VM's own address, so the per-address limit applies to each attacker. Phones come
> in through VMware's port forwarding, which hides them all behind one address, so they share one
> limit. That's why the phone remote asks for a **name**: Grafana shows the names, not the
> addresses.

Keep every load test inside the lab: only at the students' VMs.

---

## Optional: your own demo VM on the laptop

To run the target yourself instead of using a student's PC:

1. Build a VM on the laptop exactly like a student's, [complete_setup.md](complete_setup.md)
   Parts 5–10: two adapters (Bridged + NAT), and in `rivan-configure.sh` a number no student PC
   uses, e.g. `M=13`. The Bridged adapter has nothing to reach (the laptop isn't cabled), which is
   harmless; the NAT adapter gives it internet as usual.
2. Start the Grafana lab on it ([grafana_lab.md](grafana_lab.md)).
3. On the laptop: VMware → **Virtual Network Editor → VMnet8 → NAT Settings → Port Forwarding**:
   host `8080` → `<vm-nat-ip>:8080`, host `3000` → `<vm-nat-ip>:3000`.
   Your laptop already uses ports **80** and **3000** for other services (the scan shows them), so
   pick free host ports, e.g. **8180** and **3100**.
4. Phones open `http://<laptop-wifi-ip>:8180`; students flood it from their VMs with
   `bash loadtest.sh http://<laptop-wifi-ip>:8180/api/items 3000 60`. That traffic leaves their VMs
   through NAT and arrives over the Wi-Fi, so the Wi-Fi carries the flood: keep the numbers small.

---

## After class

Nothing to undo on your laptop. On the PCs the VMware port forwards can stay, or remove them in
**VMnet8 → NAT Settings**. Shut the VMs down with `sudo poweroff`.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Phone can't open `wifi-test.ps1`'s page | Wi-Fi isolates devices, or the phone is on another network (mobile data, other Wi-Fi) | Same Wi-Fi; otherwise a Wi-Fi without isolation |
| `find-lab-vms.ps1` finds nothing | VMs off, lab not started, no port forwarding, PC firewalls, or Wi-Fi isolation | Test one PC by hand: `http://<pc-wifi-ip>:8080` |
| Scan scans the wrong network | The laptop's Wi-Fi adapter has another name | `.\find-lab-vms.ps1 -Subnet 192.168.1` |
| A student's Grafana opens on their PC but not on yours | That PC's firewall or port forwarding | Their [complete_setup.md](complete_setup.md) Part 12 |
| Load test from a VM can't reach the target `10.m.1.50` | Configure script not run on one side, or the switch | Both VMs: `ping 10.m.1.4`; [complete_setup.md Part 11](complete_setup.md#part-11-check-pc--pc) |
| Your laptop can't open `http://10.m.1.50` | Expected: the laptop isn't on the LAN | Use `http://<pc-wifi-ip>:3000` / `:8080` |
