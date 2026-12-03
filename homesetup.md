# Rivan Console at home (your own PC or laptop)

This is the classroom setup from [conf.md](conf.md), changed for a home network.
Everything is the same **except the IP address**: at school it is `10.m.1.50` on "Tunay na LAN";
at home you use an address on **your** router's network.

Then follow [day1_cloudinfra.md](day1_cloudinfra.md) exactly as in class.

---

## 1. What you need

| | Minimum | Better |
|---|---|---|
| CPU | 4 cores, **virtualization ON** (Intel VT-x / AMD-V) | 6+ cores |
| RAM (host) | 12 GB | 16 GB or more |
| Free disk | 60 GB | 100 GB on an SSD |
| OS | Windows 10/11 64-bit | |
| Software | **VMware Workstation Pro** (free for personal use), **SecureCRT** (or Windows Terminal / PuTTY), a browser | |
| ISO | `ubuntu-24.04.5-live-server-amd64.iso` (about 4 GB) from ubuntu.com, saved in **Downloads** | |
| Internet | Needed for the install (about 3 GB of downloads) | |

**Check virtualization:** Task Manager → **Performance → CPU** → *Virtualization: Enabled*.
If it says *Disabled*, turn on **Intel VT-x** / **SVM (AMD-V)** in your BIOS/UEFI.

> 8 GB laptop? Give the VM **6 GB** and 2 CPUs. The console runs, but launch only a few instances / one RDS at a time.

---

## 2. Choose how the VM joins your network

| Option | Use it when | The console is reachable from |
|---|---|---|
| **A. Bridged** (recommended) | You're on home **Ethernet**, or Wi-Fi that allows it | Your PC **and** other devices at home (phone, second laptop) |
| **B. NAT** | Bridged gets no internet (common on some Wi-Fi, hotel, school or phone hotspot networks) | **Only this PC** |

You can switch later (VM → Settings → Network Adapter). If you do, run the configure script again with the new address.

---

## 3. Find your network's values (Windows)

Open **PowerShell** on your PC:

```powershell
ipconfig
```

Look at the adapter you use for internet (**Wi-Fi** or **Ethernet**):

```
Wireless LAN adapter Wi-Fi:
   IPv4 Address. . . . . . . . . . . : 192.168.1.23
   Subnet Mask . . . . . . . . . . . : 255.255.255.0
   Default Gateway . . . . . . . . . : 192.168.1.1
```

Write down your values. The example uses `192.168.1.x`; yours may be `192.168.0.x`, `192.168.100.x`, `10.0.0.x`, and so on.

| You need | Example | How to get it |
|---|---|---|
| **IP for the VM** | `192.168.1.200` | Same first three numbers as your PC; pick a last number that **nothing else uses**. Prefer a high one such as **200–240** (usually outside the router's DHCP range). |
| Prefix | `24` | Subnet mask `255.255.255.0` = `/24`. |
| **Gateway** | `192.168.1.1` | *Default Gateway* from `ipconfig`. |
| DNS | `8.8.8.8`, `1.1.1.1` | Keep as is. |

**Make sure the IP is free:**
```powershell
ping 192.168.1.200
```
You want *Request timed out* / *Destination host unreachable*. If it **replies**, pick another number.

*(Best, optional:* in your router's admin page, reserve the address or shrink the DHCP pool so it can never be handed out.)*

### If you chose NAT (option B)

VMware → **Edit → Virtual Network Editor → VMnet8** → note **Subnet IP** (for example `192.168.207.0`) → **NAT Settings…** → note **Gateway IP** (usually `.2`, for example `192.168.207.2`).
Use VM IP `192.168.207.50`, prefix `24`, gateway `192.168.207.2`. **Do not** change VMnet8 at home; just read its values.

---

## 4. Create the VM

Follow **conf.md Part 1** (VMware New Virtual Machine wizard) with these differences:

- **Network Adapter:**
  - Option A: **Bridged** → **Configure Adapters** → tick **only** your real Wi-Fi or Ethernet adapter (untick Hyper-V, VPN and Bluetooth adapters).
  - Option B: **NAT**.
- **Memory:** 8 GB (6 GB on an 8 GB laptop). **Processors:** 4 (2 on small laptops). **Disk:** 60 GB.

## 5. Install Ubuntu

Follow **conf.md Part 2**. On the **Network configuration** screen choose **Edit IPv4 → Manual** and type **your home values**:

| Field | Classroom | Home example (Bridged) | Home example (NAT) |
|---|---|---|---|
| Subnet | `10.m.1.0/24` | `192.168.1.0/24` | `192.168.207.0/24` |
| Address | `10.m.1.50` | `192.168.1.200` | `192.168.207.50` |
| Gateway | `10.m.1.4` | `192.168.1.1` | `192.168.207.2` |
| Name servers | `8.8.8.8,1.1.1.1` | `8.8.8.8,1.1.1.1` | `8.8.8.8,1.1.1.1` |

Profile: name `rivan`, server name `rivan-home`, user **`rivan`**, password **`C1sc0123`** (same as class, or your own).
Tick **Install OpenSSH server**. No snaps.

## 6. Check the internet in the VM

Log in on the VMware console:
```bash
ip -4 addr          # shows your home IP, e.g. 192.168.1.200/24
ping -c 3 192.168.1.1          # your gateway
ping -c 3 8.8.8.8              # internet
ping -c 3 google.com           # DNS
```
All three must answer. If not, see Troubleshooting below.

## 7. SSH in with SecureCRT

**Quick Connect** → Protocol SSH2, Hostname = **your VM IP** (`192.168.1.200`), Port 22, Username `rivan` → **Connect** → **Accept & Save** the host key → password.

*(No SecureCRT? In PowerShell: `ssh rivan@192.168.1.200`.)*

## 8. Download and run the scripts

Same as conf.md Parts 5–9, but **edit three lines** in the configure script instead of only `M`:

```bash
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-install.sh
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-configure.sh
sudo bash rivan-install.sh
nano rivan-configure.sh
```

In nano change:

```bash
M=1                          # any number 1-254 (only used for the host name rivan-1)
...
IP="192.168.1.200"           # was "10.${M}.1.50"   → your VM IP
PREFIX=24
GATEWAY="192.168.1.1"        # was "10.${M}.1.4"    → your router
```

Save (**Ctrl+O**, Enter, **Ctrl+X**) and run:

```bash
sudo bash rivan-configure.sh          # answer y when it shows your IP
```

> Your SSH session may freeze for a moment when the network is re-applied. If the IP did not change, it continues;
> if it did, reconnect SecureCRT to the new address.

Then:

```bash
git clone https://github.com/Gabi-comm/Rivan-Management-Console.git
cp ~/rivan.env ~/Rivan-Management-Console/.env
exit                                   # log out and back in, so the docker group applies
```

Reconnect, then:

```bash
cd ~/Rivan-Management-Console
docker compose up -d --build           # first time: 20–40 minutes
docker compose ps
```

`nginx`, `web`, `shell-gateway`, `rds-agent`, `ec2-agent`, `eks-agent` and `mailpit` must show **running**.
The five `ec2-image-*` containers also show **Up** (they hold the EC2 AMI images); `shell-image` only builds an image and stops. Both are normal.

## 9. Open the console

On your PC's browser: **`http://192.168.1.200`** (your VM IP) → **Create a new Rivan account** → verify the e-mail in Mailpit at **`http://192.168.1.200:8025`**.

With **Bridged**, your phone on the same Wi-Fi can open the same address.
With **NAT**, only this PC can.

✅ You're ready: continue with [day1_cloudinfra.md](day1_cloudinfra.md).

---

## Daily use

- **Start:** power on the VM in VMware and wait ~1 minute. Docker starts the console by itself.
- **Stop:** in SecureCRT `sudo poweroff` (or VMware → *Suspend*). Don't just close VMware while it's running.
- **Update to the newest version:**
  ```bash
  cd ~/Rivan-Management-Console && git pull && docker compose up -d --build
  ```
- **Your home network changed** (new router, moved house): edit `IP` and `GATEWAY` in `~/rivan-configure.sh` again and re-run it.
  It keeps your secrets, so accounts and data stay. Then `docker compose up -d`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `ping` gateway fails (Bridged) | VMnet0 is bridged to the wrong adapter. **Edit → Virtual Network Editor → Change Settings → VMnet0 → Bridged to:** your real Wi-Fi/Ethernet adapter (not *Automatic*). |
| Gateway pings, internet doesn't | Wrong gateway or DNS typed. Check `cat /etc/netplan/60-rivan.yaml`, fix the script values and re-run it. |
| Bridged on Wi-Fi never works | Some Wi-Fi networks allow only one device per connection. Switch the VM to **NAT** (option B). |
| Your PC can't reach the VM, but the VM has internet | Windows Firewall/VPN on the PC, or you used NAT and are browsing from another device. Disconnect VPNs and try from the same PC. |
| Two devices fight over the IP (connection drops) | Your router gave that IP to something else. Pick a different number and reserve it in the router. |
| "This host supports Intel VT-x, but it is disabled" | Turn on virtualization in BIOS/UEFI. |
| VM is very slow | Close other apps, give the VM more RAM, put the VM on an SSD. |
| Console page doesn't load | In the VM: `cd ~/Rivan-Management-Console && docker compose ps` then `docker compose logs -f web`. |
| Laptop goes to sleep and the VM loses network | After waking: `sudo netplan apply` in the VM, or restart the VM. |
