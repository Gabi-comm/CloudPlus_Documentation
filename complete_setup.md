# Complete classroom setup (all steps, in order)

One guide with everything, from a blank switch to the Grafana DDoS demo. It repeats what the other
guides say so you can follow it on its own. The other guides have more detail and screenshots:
[switch_setup.md](switch_setup.md), [conf.md](conf.md), [grafana_lab.md](grafana_lab.md),
[classroom_network.md](classroom_network.md).

**Rule for this setup:** you change only the **switch** and **VMware**. Windows network settings on
the PCs (IP, gateway, DNS) are not touched.

This guide is for the **student PCs**. The instructor laptop isn't on the LAN (Wi-Fi only); its
steps are in [instructor_guide.md](instructor_guide.md).

---

## The plan

```
        Catalyst 3560 RIVAN-CORE (gateway 10.1.1.4 … 10.12.1.4, lab LAN only, no internet)
            ┌──────────┬───────────────┬────────────────┐
           PC 1       PC 2     …      PC 12         (wired, ports 1 to 12)
            │ Wi-Fi     │ Wi-Fi         │ Wi-Fi
            └───────────┴───────┬───────┘
                       classroom Wi-Fi  ── Internet
                         │          │
                    phones    instructor laptop (Wi-Fi only)

 Inside every PC, the Ubuntu VM has two network adapters:
   adapter 1  Bridged → wired LAN → switch   10.m.1.50   VM ↔ VM across the class (the switch)
   adapter 2  NAT     → the PC's Wi-Fi        DHCP        internet, the PC's own browser/SecureCRT,
                                                          and phones + instructor via port forwarding
```

| Who / what | Address | Used for |
|---|---|---|
| Switch | `10.m.1.4` for every PC `m` (1 to 12) | Routes between the PCs' VMs. **No internet** |
| VM adapter 1 (Bridged) | `10.m.1.50` | Other VMs, the load test between VMs |
| VM adapter 2 (NAT) | from VMware DHCP, e.g. `192.168.207.128` | Internet. How **its own PC** opens the VM |
| Student PC's Wi-Fi | its own, e.g. `192.168.1.21` | Phones and the instructor open the VM here (`:8080`, `:3000`), Part 12 |
| Login | user `rivan`, password `C1sc0123` | VM, switch (`enable` / telnet) |

> **Why does the PC open its VM at the NAT address, not `10.m.1.50`?** The PC's own wired
> adapter has no `10.m.1.x` address (we don't touch Windows), so it can't reach the bridge side.
> VMware always lets a PC reach its own VMs on the NAT network. Other VMs use `10.m.1.50`.

**Order:**

| Part | Who | Where | Time |
|---|---|---|---|
| 1. Switch | Instructor | console cable + SecureCRT | 15 min, once |
| 2. Instructor laptop | Instructor | [instructor_guide.md](instructor_guide.md) | 10 min, once |
| 3. Push the scripts | Instructor | GitHub | 2 min, once |
| 4. VMware on each PC | Instructor or student | each PC | 5 min |
| 5. Create the VM | Student | VMware | 5 min |
| 6. Install Ubuntu | Student | VM window | 15 min |
| 7. Check the network, find the NAT address | Student | VM window | 5 min |
| 8. SecureCRT | Student | PC | 2 min |
| 9. Setup scripts | Student | SecureCRT | 20 min |
| 10. Rivan Console | Student | SecureCRT + browser | 20–40 min |
| 11. Check PC ↔ PC | Everyone | VMs | 5 min |
| 12. Phones and instructor access | Student | VMware on each PC | 5 min |
| 13. Grafana lab + DDoS demo | Students | VMs + phones | 75 min |

---

## Part 1. The switch (instructor, once)

### 1.1 Connect to the console

You need a **USB-to-RJ45 console cable**, or the blue **rollover cable (RJ45 → DB9) plus a
USB-to-serial adapter**. Plug the RJ45 end into the switch port labelled **CONSOLE** (not ports 1 to 12).

1. Plug the USB end into the laptop.
2. **Device Manager → Ports (COM & LPT)**: note the new port, e.g. *USB Serial Port (COM3)*.
   **COM1** ("Communications Port") is the laptop's built-in port, **not** the cable. If nothing new
   appears, check *Other devices* for a yellow mark and install the driver (Prolific, Silicon Labs
   CP210x, FTDI or CH340).
3. **SecureCRT → File → Quick Connect**: Protocol **Serial**, Port = the new COM port, Baud **9600**,
   Data bits **8**, Parity **None**, Stop bits **1**, **untick** RTS/CTS, DTR/DSR and XON/XOFF.
4. **Connect** and press **Enter** 2 to 3 times.

If it asks *Would you like to enter the initial configuration dialog? [yes/no]:* type **`no`**,
Enter, and Enter again until you see `Switch>`.

### 1.2 Paste the configuration

Paste **one block at a time** and wait for the prompt before the next. At 9600 baud a long paste
can lose lines.

**Block 1: name, passwords, routing**

```
enable
configure terminal
hostname RIVAN-CORE
no ip domain-lookup
enable secret C1sc0123
ip routing
```

**Block 2: one gateway for each PC**

```
interface vlan 1
 ip address 10.1.1.4 255.255.255.0
 ip address 10.2.1.4 255.255.255.0 secondary
 ip address 10.3.1.4 255.255.255.0 secondary
 ip address 10.4.1.4 255.255.255.0 secondary
 ip address 10.5.1.4 255.255.255.0 secondary
 ip address 10.6.1.4 255.255.255.0 secondary
 ip address 10.7.1.4 255.255.255.0 secondary
 ip address 10.8.1.4 255.255.255.0 secondary
 ip address 10.9.1.4 255.255.255.0 secondary
 ip address 10.10.1.4 255.255.255.0 secondary
 ip address 10.11.1.4 255.255.255.0 secondary
 ip address 10.12.1.4 255.255.255.0 secondary
 no ip redirects
 no shutdown
exit
```

**Block 3: the 12 ports**

```
interface range fastEthernet 0/1 - 12
 switchport mode access
 spanning-tree portfast
 no shutdown
exit
```

**Block 4: console, remote login, save**

```
line console 0
 logging synchronous
line vty 0 4
 password C1sc0123
 login
 transport input telnet ssh
end
write memory
```

`write memory` must answer `[OK]`.

### 1.3 Cable everything

Plug every student PC's **wired** adapter into ports 1 to 12, in any order. The instructor laptop
stays on Wi-Fi only (unplug the console cable when you're done).

### 1.4 Check

On the switch:

```
show ip interface brief        ! Vlan1  up  up (needs at least one PC cabled)
show running-config interface vlan 1     ! the 12 addresses 10.1.1.4 … 10.12.1.4
```

The PCs themselves have no `10.m.1.x` address, so they can't ping the switch from Windows. The real
check comes from the VMs in Part 7 (`ping 10.m.1.4`) and Part 11.

| Problem | Fix |
|---|---|
| SecureCRT stays black | Wrong COM port, RJ45 not in CONSOLE, or flow control ticked |
| `% Invalid input` on `interface range fastEthernet 0/1 - 12` | Run `show ip interface brief` and use the port names it shows |
| Vlan1 is `down` | No cable is connected yet, or `no shutdown` missing under `interface vlan 1` |

---

## Part 2. Instructor laptop (once)

The instructor laptop is on Wi-Fi only. Its steps (checking the Wi-Fi lets devices talk to each
other, finding the students' VMs, the demo) are in **[instructor_guide.md](instructor_guide.md)**.
Nothing on the student PCs depends on it.

---

## Part 3. Push the scripts to GitHub (instructor, once)

The VMs download `rivan-install.sh` and `rivan-configure.sh` from GitHub, not from your laptop. The
configure script now handles the two adapters, so push it before class:

```powershell
cd C:\Users\Administrator\Documents\GitHub\Rivan-Management-Console
git add scripts/lab/rivan-configure.sh
git commit -m "rivan-configure: Bridged LAN + NAT internet adapters"
git push
```

Check in a browser: `https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-configure.sh`
must contain `NAT_IF`.

---

## Part 4. VMware on each PC

On every PC, in VMware → **Edit → Virtual Network Editor → Change Settings**:

| Network | Setting |
|---|---|
| **VMnet0** | Type **Bridged**, **Bridged to: the wired Ethernet adapter** (the one cabled to the switch). Not *Automatic*, not Wi-Fi |
| **VMnet8** | Type **NAT**, **Use local DHCP service** ticked, **Connect a host virtual adapter** ticked. These are the defaults: leave them. Don't change the subnet |

**Apply → OK**.

Also check:
- [ ] The PC has **Wi-Fi internet** (the VM's internet comes from it).
- [ ] `ubuntu-24.04.5-live-server-amd64.iso` is in **Downloads** (copy it from a USB drive).
- [ ] 16 GB RAM, 60 GB free disk, virtualization on (Task Manager → Performance → CPU → *Virtualization: Enabled*).

---

## Part 5. Create the VM

1. **File → New Virtual Machine → Typical → Next**.
2. **Installer disc image file (iso)** → the Ubuntu ISO in Downloads → **Next**.
3. Name **`Rivan-Lab-m`** (your PC number, e.g. `Rivan-Lab-1`) → **Next**.
4. Disk **40 GB**, *Split virtual disk into multiple files* → **Next**.
5. **Untick** *Power on this virtual machine after creation* → **Customize Hardware…**

In **Customize Hardware**:

| Item | Setting |
|---|---|
| Memory | **8192 MB** (4096 MB minimum) |
| Processors | **4** in total (2 on small PCs) |
| Network Adapter | **Bridged** (*Replicate physical network connection state* unticked) |
| **Add… → Network Adapter** | the new **Network Adapter 2** → **NAT**, **Connect at power on** ticked |

**Close → Finish → Power on this virtual machine**.

---

## Part 6. Install Ubuntu

Keyboard only: arrows/Tab move, Enter selects, Space ticks, **Ctrl+Alt** releases the mouse.

1. **Try or Install Ubuntu Server** → **English** → *Continue without updating* → keyboard
   **English (US)** → **Done** → **Ubuntu Server** → **Done**.
2. **Network:** you see **two** adapters (names vary, e.g. `ens33` and `ens37`):

   | Shows | It is | Do |
   |---|---|---|
   | *autoconfiguration failed* | **Bridged** | select it → **Edit IPv4** |
   | `DHCPv4 192.168.x.x/24` (or similar) | **NAT** | leave it |

   On the Bridged one: **IPv4 Method: Manual**

   | Field | Value | PC 1 |
   |---|---|---|
   | Subnet | `10.m.1.0/24` | `10.1.1.0/24` |
   | Address | `10.m.1.50` | `10.1.1.50` |
   | Gateway | **leave empty** | |
   | Name servers | `8.8.8.8,1.1.1.1` | |

   **Save → Done**. (Subnet ends in `.0`; typing `.50` there gives *has host bits set*.)
3. **Proxy:** empty → **Done**. **Mirror:** wait for the test to pass → **Done**. If it fails, the NAT
   adapter has no address or the PC has no internet.
4. **Storage:** **Use an entire disk**, **untick** *Set up this disk as an LVM group* → **Done →
   Done → Continue**.
5. **Profile:** name `Rivan`, server name **`rivan-m`** (e.g. `rivan-1`), username **`rivan`**,
   password **`C1sc0123`**.
6. **Ubuntu Pro:** *Skip for now*. **SSH:** tick **Install OpenSSH server**. **Snaps:** tick
   **nothing** (not docker).
7. Wait for **Installation complete!** → **Reboot Now** (Enter if asked to remove the medium).
8. Log in: `rivan` / `C1sc0123`.

---

## Part 7. Check the network and find the NAT address

In the VM window:

```bash
ip -br a
```

```
lo      UNKNOWN  127.0.0.1/8
ens33   UP       10.1.1.50/24          ← Bridged: other VMs, instructor, phones
ens37   UP       192.168.207.128/24    ← NAT: internet, and YOUR PC opens the VM here
```

**Write down the NAT address** (the one that is not `10.m.1.50`). Below it is called `<nat-ip>`.

```bash
ping -c 3 8.8.8.8          # internet (NAT)
ping -c 3 google.com       # DNS
ping -c 3 10.m.1.4         # the switch (your PC's gateway)
```

| Problem | Fix |
|---|---|
| Only one adapter | Shut down, add Network Adapter 2 = NAT (Part 5), power on |
| `8.8.8.8` fails | VM → Settings → Network Adapter 2: **NAT**, **Connected** ticked; then `sudo netplan apply` |
| `10.m.1.4` fails | VMnet0 bridged to the wrong adapter, cable out, or switch not set up (Part 1, Part 4) |

Reaching **other** PCs' VMs needs the route the configure script adds in Part 9.

---

## Part 8. SecureCRT

**File → Quick Connect**: Protocol **SSH2**, Hostname **`<nat-ip>`**, Port **22**, Username
**`rivan`** → **Connect** → **Accept & Save** the host key → password `C1sc0123`.

(No SecureCRT? PowerShell: `ssh rivan@<nat-ip>`.)

> Don't run `do-release-upgrade` if the login message offers it. The lab is built on 24.04.

---

## Part 9. Setup scripts

```bash
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-install.sh
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-configure.sh
sudo bash rivan-install.sh
```

The install script takes 5 to 15 minutes and ends with *Everything Rivan Console needs is
installed.* Don't type while it runs.

Set your PC number:

```bash
nano rivan-configure.sh          # change M=0 to your PC number, e.g. M=1
                                 # Ctrl+O, Enter, Ctrl+X
sudo bash rivan-configure.sh
```

Before you answer `y`, it shows which adapter it picked for what. Check it:

```
  VM address     : 10.1.1.50/24 on ens33 (Bridged, classroom LAN)
  Classroom LAN  : 10.0.0.0/8 via 10.1.1.4 (the switch)
  Internet       : ens37 (NAT, address from VMware DHCP)
  Is this right? [y/N]
```

If the two adapter names are the wrong way round, answer `n` and run it with the names given
explicitly, e.g. `sudo LAN_IF=ens33 NAT_IF=ens37 bash rivan-configure.sh`.

It sets the host name `rivan-m`, the netplan (Bridged: `10.m.1.50` + route `10.0.0.0/8` via the
switch; NAT: DHCP + internet), the firewall (22, 80, 3000, 5000, 8025, 8080, 9000, 20000–23999) and
`~/rivan.env`. SecureCRT stays connected because it uses the NAT address.

---

## Part 10. Rivan Console

```bash
git clone https://github.com/Gabi-comm/Rivan-Management-Console.git
cp ~/rivan.env ~/Rivan-Management-Console/.env
exit
```

Reconnect SecureCRT (File → Reconnect) so the docker group applies, then:

```bash
cd ~/Rivan-Management-Console
docker compose up -d --build       # first time: 20–40 minutes
docker compose ps
```

`nginx`, `web`, `shell-gateway`, `rds-agent`, `ec2-agent`, `eks-agent` and `mailpit` must show
**running** (the five `ec2-image-*` show Up too; `shell-image` stops after building: normal).

**Open it from your PC:** browser → **`http://<nat-ip>`** → **Create a Rivan account**.
The verification e-mail is in Mailpit at **`http://<nat-ip>:8025`**. If the sign-up page's Mailpit
link points to `10.m.1.50:8025`, use `http://<nat-ip>:8025` instead: same inbox.

Other PCs' VMs reach the same console at `http://10.m.1.50` over the switch.

---

## Part 11. Check PC ↔ PC

From any VM (SecureCRT):

```bash
ping -c 3 10.m.1.4         # your own gateway (the switch)
ping -c 3 10.1.1.50        # PC 1's VM (use any other PC number)
curl -sI http://10.1.1.50 | head -1      # another PC's console answers: HTTP/1.1 200 or 307
```

From the switch console, check every VM at once:

```
ping 10.1.1.50
ping 10.2.1.50
! … up to 10.12.1.50
```

| Problem | Fix |
|---|---|
| Own switch pings, other VMs don't | The configure script didn't run (Part 9), or `ip routing` missing on the switch |
| One PC never answers | Its VMnet0 is bridged to the wrong adapter, its cable is out, or two PCs used the same number |

---

## Part 12. Phones and instructor access (VMware port forwarding, each PC)

Phones and the instructor laptop are on the Wi-Fi, not the switch, so they can't reach
`10.m.1.50`. Instead, each PC's **VMware NAT** forwards two ports from the PC's Wi-Fi address to its
VM. This is a VMware setting only: Windows' IP, gateway and DNS stay as they are.

**1. Find the VM's NAT address** (Part 7): `ip -br a` in the VM, the one that is not `10.m.1.50`.

> VMware's port forwarding points at that exact address. If it ever changes (`ip -br a` shows a
> new one), edit the two rules below to match.

**2. Add the forwards** in VMware → **Edit → Virtual Network Editor → Change Settings** →
select **VMnet8** → **NAT Settings…** → under **Port Forwarding** click **Add…** twice:

| Host port | Type | Virtual machine IP address | Virtual machine port | Description |
|---|---|---|---|---|
| `8080` | TCP | `<nat-ip>` | `8080` | Phone remote |
| `3000` | TCP | `<nat-ip>` | `3000` | Grafana |

**OK → Apply → OK**.

**3. Find the PC's Wi-Fi address** (Windows, PowerShell or cmd): `ipconfig` → *Wireless LAN adapter
Wi-Fi* → **IPv4 Address**, e.g. `192.168.1.21`. Below it is called `<pc-wifi-ip>`. Write it on a
sticky note on the monitor: phones type it.

**4. Test from a phone** on the same Wi-Fi (after the Grafana lab is running, Part 13):
`http://<pc-wifi-ip>:8080`.

| Problem | Cause | Fix |
|---|---|---|
| Works on the PC (`http://<nat-ip>:8080`), not from the phone | Windows Firewall on the PC blocks incoming 8080/3000 | Allow the two ports on that PC (a Windows change: ask the instructor) |
| No PC works from any phone | The Wi-Fi blocks devices from talking to each other (client isolation) | Test with [instructor_guide.md](instructor_guide.md) Part 1. Use a Wi-Fi without isolation, e.g. a phone hotspot or your own router |
| Worked before, stopped | The VM's NAT address changed | `ip -br a`, then fix the two rules |
| Phone opens it, but everyone looks like one caller in Grafana | Normal: through VMware NAT every request comes from the same address | The phone remote's **name** box tells them apart |

---

## Part 13. Grafana lab and the DDoS demo

Follow [grafana_lab.md](grafana_lab.md) on each VM. It has every file to paste. The short version:

```bash
mkdir -p ~/inventory-lab/{db,app/static,phone/html,grafana/provisioning/datasources,grafana/provisioning/dashboards,grafana/dashboards}
cd ~/inventory-lab
# create the files from grafana_lab.md steps 3 to 6 and 9.1
docker compose up -d --build
docker compose ps          # db healthy; api, phone, grafana running
```

| Opens | From the student's PC | From other VMs | From phones and the instructor laptop |
|---|---|---|---|
| Inventory UI | `http://<nat-ip>:5000` | `http://10.m.1.50:5000` | — |
| Phone remote | `http://<nat-ip>:8080` | `http://10.m.1.50:8080` | `http://<pc-wifi-ip>:8080` |
| Grafana (`admin` / `C1sc0123`) | `http://<nat-ip>:3000` | `http://10.m.1.50:3000` | `http://<pc-wifi-ip>:3000` |

**The demo:**

1. Students open Grafana → **Dashboards → Lab → Lab Inventory**.
2. Phones open the phone remote, type a name, tap GET / POST / PUT / DELETE. Each tap shows on the
   dashboard within 5 seconds, by name.
3. **Flood (protection off):** on the VM, `bash loadtest.sh http://localhost:8080/api/items 3000 60`.
   Or from **another PC's VM** over the switch: `bash loadtest.sh http://10.m.1.50:8080/api/items 3000 60`.
   *Requests / sec* and *Response time* climb; *Rejected (429)* stays 0.
4. **Defend:** in `phone/default.conf` remove the `#` before `limit_req`, then
   `docker compose restart phone` and run the flood again. *Rejected (429)* rises and response time
   stays flat.

Only aim the load test at the lab VMs.

---

## Final checklist

| # | Check | How |
|---|---|---|
| 1 | Switch saved | `show running-config` has `RIVAN-CORE` and 12 addresses on Vlan1 |
| 2 | Script pushed | the raw GitHub URL contains `NAT_IF` |
| 3 | Each VM: two adapters | `ip -br a`: `10.m.1.50` + a NAT address |
| 4 | Each VM: internet | `ping -c 3 google.com` |
| 5 | Each VM: switch and other VMs | `ping -c 3 10.m.1.4` and another PC's `10.m.1.50` |
| 6 | Console from own PC | `http://<nat-ip>` |
| 7 | Port forwards | VMnet8 → NAT Settings shows 8080 and 3000 to `<nat-ip>` |
| 8 | Phones | `http://<pc-wifi-ip>:8080` opens the phone remote |
| 9 | Instructor sees every VM | [instructor_guide.md](instructor_guide.md): `find-lab-vms.ps1` lists all PCs |
| 10 | Demo | flood raises the graphs; rate limit raises 429s |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| SecureCRT to the switch stays black | Wrong COM port / cable / flow control | Part 1.1 |
| Ubuntu mirror test fails | NAT adapter missing or the PC has no internet | Part 5, Part 4 |
| VM has internet, can't reach other VMs | Configure script not run, or wrong adapter picked | Part 9 (`LAN_IF` / `NAT_IF`) |
| VM reaches other VMs, no internet | NAT adapter disconnected | VM → Settings → Network Adapter 2 → Connected |
| PC's browser can't open `http://10.m.1.50` | Expected: the PC has no address on the wired LAN | Use `http://<nat-ip>` from the PC itself |
| `<nat-ip>` changed | VMware DHCP gave a new address | `ip -br a`; update the Part 12 port forwards |
| Phone can't open `:8080` | Port forward missing, firewall on the PC, Wi-Fi isolation, or the lab isn't running | Part 12 |
| Two PCs keep dropping | Same PC number used twice | Each PC its own `M` |
| `permission denied ... docker.sock` | Didn't log out after the install script | `exit` and reconnect |
