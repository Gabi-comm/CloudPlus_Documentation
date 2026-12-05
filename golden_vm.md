# Build once, copy to every PC (Rivan Console master VM)

Everything needed to rebuild the classroom's Rivan Console VM from scratch, exactly as it is set up
now, then zip it and put a working copy on every PC.

- **Part A:** build the master VM once (about 90 minutes).
- **Part B:** prepare it and zip it.
- **Part C:** on every PC, unzip and adapt it (about 10 minutes per PC).
- **Part D:** what students need to know, daily use, troubleshooting.

More detail and screenshots: [conf.md](conf.md).

---

## The configuration

| Item | Value |
|---|---|
| VM name / folder | `Rivan-Console`, e.g. `D:\__RivanVMs\CloudPlus\Rivan-Console` |
| OS | Ubuntu Server 24.04.5 LTS (`ubuntu-24.04.5-live-server-amd64.iso`) |
| Disk | 40 GB, **no LVM** |
| Memory / CPU | 8 GB recommended (4 GB minimum), 4 or more CPUs |
| Login | user **`rivan`**, password **`C1sc0123`** |
| Host name | `rivan-m` (master: `rivan-12`) |
| Network Adapter 1 | **Bridged** (VMnet0 → the PC's wired adapter), *Replicate physical network connection state* **unticked** |
| Network Adapter 2 | **NAT** (VMnet8), **Connect at power on** |
| `ens33` (Bridged) | `10.m.1.50/24`, route `10.0.0.0/8` via `10.m.1.4`, DNS `8.8.8.8, 1.1.1.1`, **no default gateway** |
| `ens34` (NAT) | DHCP from VMware: internet and the default route |
| Console | Docker Compose in `~/Rivan-Management-Console`, starts at boot |
| `m` | the PC's number. Master = **12** |

```
 PC (Windows)                                       Classroom LAN (switch, 10.m.1.4)
 ┌────────────────────────────────────────┐                ▲
 │ VMware: Rivan-Console VM               │                │
 │   ens33  Bridged  10.m.1.50 ───────────┼────────────────┘  other PCs' VMs
 │   ens34  NAT      DHCP ──── VMware NAT ── PC's own internet
 │   Docker: Rivan Console :80, Mailpit :8025, S3 :9000, EC2/RDS ports
 │ Browser / SecureCRT on this PC ──▶ the VM's NAT address (ens34)
 └────────────────────────────────────────┘
```

---

## Part A. Build the master VM (once)

### A1. Before you start (on the PC that builds it)

- **VMware Workstation Pro 17** (free). *Player* has no Virtual Network Editor.
- The Ubuntu ISO in **Downloads**.
- Internet on the PC.
- VMware → **Edit → Virtual Network Editor → Change Settings**:
  - **VMnet0**: Bridged to **the wired Ethernet adapter** (not *Automatic*, not Wi-Fi).
  - **VMnet8**: NAT, *Use local DHCP service* ticked (the default; don't change it).

### A2. Create the VM

1. **File → New Virtual Machine → Typical** → ISO → name **`Rivan-Console`** → disk **40 GB** →
   untick *Power on after creation* → **Customize Hardware**.
2. Memory **8192 MB**, Processors **4**.
3. **Network Adapter**: **Bridged**, *Replicate physical network connection state* **unticked**.
4. **Add… → Network Adapter** → **Network Adapter 2**: **NAT**, *Connect at power on* ticked.
5. **Close → Finish → Power on**.

### A3. Install Ubuntu

| Screen | Choose |
|---|---|
| Language / keyboard | English, English (US), *Continue without updating* |
| Network | Two adapters. The one with *autoconfiguration failed* (`ens33`) → **Edit IPv4 → Manual**: Subnet `10.12.1.0/24`, Address `10.12.1.50`, Gateway **empty**, Name servers `8.8.8.8,1.1.1.1`. Leave the DHCP one (`ens34`) as it is |
| Proxy / mirror | empty; wait for the mirror test to pass |
| Storage | Use an entire disk, **untick** *Set up this disk as an LVM group* |
| Profile | name `Rivan`, server `rivan-12`, user `rivan`, password `C1sc0123` |
| Ubuntu Pro | Skip for now |
| SSH | tick **Install OpenSSH server** |
| Snaps | none |

**Reboot Now**, then log in as `rivan`.

### A4. Install the requirements

```bash
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-install.sh
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-configure.sh
sudo bash rivan-install.sh                 # 5–15 min: Docker, Sysbox, MySQL/MariaDB/PostgreSQL images
```

### A5. Configure (and fix the network)

```bash
nano rivan-configure.sh                    # M=0 → M=12, Ctrl+O, Enter, Ctrl+X
sudo bash rivan-configure.sh               # answer y
```

The script expects one adapter, so it puts `10.12.1.50` on the NAT adapter. Put it back right away,
on the **VMware console**:

```bash
M=12
sudo tee /etc/netplan/60-rivan.yaml >/dev/null <<EOF
network:
  version: 2
  ethernets:
    ens33:
      dhcp4: false
      addresses: [10.$M.1.50/24]
      routes:
        - to: 10.0.0.0/8
          via: 10.$M.1.4
      nameservers:
        addresses: [8.8.8.8, 1.1.1.1]
    ens34:
      dhcp4: true
      dhcp4-overrides:
        route-metric: 100
EOF
sudo chmod 600 /etc/netplan/60-rivan.yaml
sudo ip addr flush dev ens34
sudo netplan apply
```

Check:

```bash
ip -br a            # ens33 10.12.1.50/24, ens34 a NAT address
ping -c 2 8.8.8.8   # replies
```

(`Failed to reload network settings … Falling back to a hard restart` is harmless.)

### A6. Install the console

```bash
git clone https://github.com/Gabi-comm/Rivan-Management-Console.git
cp ~/rivan.env ~/Rivan-Management-Console/.env
exit                                       # log out and back in (docker group)
```

Log back in, then:

```bash
cd ~/Rivan-Management-Console
docker compose up -d --build               # 20–40 min the first time
docker compose ps                          # nginx, web, shell-gateway, rds-agent, ec2-agent, eks-agent, mailpit running
```

### A7. Smoke test (recommended)

Open the console from the PC at `http://<nat-ip>` (`ip -br a`, the `ens34` address) and run
[conf.md 11.6](conf.md#116-smoke-test-instructor-10-minutes-on-one-vm): sign up, VPC, IGW, security
groups, EC2 + SSH, RDS + `mysql`, S3, access key + `aws s3 ls`, S3 gateway endpoint. Then delete
what you created (Day 1 *Cleanup* order).

---

## Part B. Prepare the master and zip it

### B1. Optional: start every copy with an empty console

Accounts and resources made on the master go into every copy. To ship it empty (the Docker images
stay, so nothing has to be rebuilt):

```bash
cd ~/Rivan-Management-Console
docker compose down -v                     # deletes ALL console data: accounts, VPCs, instances, DBs, buckets
docker compose up -d
docker compose ps                          # all running again
```

### B2. Power off and zip

1. In the VM: `sudo poweroff`. **Not** *Suspend*.
2. **VM → Settings → CD/DVD (SATA)**: untick **Connected** and **Connect at power on**. Otherwise
   every copy looks for `D:\__RivanVMs\CloudPlus\ubuntu-24.04.5-live-server-amd64.iso` on its own PC
   and warns at power-on.
3. **Close VMware completely.**
4. Zip the VM folder (`Rivan-Console`). **Leave out** the `Rivan-Console.vmx.lck` folder if it's
   there. The `vmware*.log` and `mksSandbox*.log` files can be left out too.
5. Name it, for example, `Rivan-Console-master.zip`.

> Zipping while the VM is open, or with the `.lck` folder inside, gives *Cannot open the disk … or
> one of the snapshot disks it depends on* on the other PCs.

---

## Part C. On every PC

### C1. Prepare VMware (once per PC)

VMware **Workstation Pro** → **Edit → Virtual Network Editor → Change Settings**:

| Network | Setting |
|---|---|
| **VMnet0** | Bridged to **this PC's wired Ethernet adapter** (not *Automatic*, not Wi-Fi) → **Apply** |
| **VMnet8** | NAT with *Use local DHCP service* (the default). Don't change it |

Make sure the PC's Ethernet cable is in the classroom switch and the PC has internet.

### C2. Unzip and open

1. Extract the zip to a local drive, e.g. `D:\__RivanVMs\CloudPlus\Rivan-Console`.
   (Faster: extract once to a USB drive and copy the extracted folder to each PC.)
2. VMware → **File → Open** → `Rivan-Console.vmx`.
3. **VM → Settings**:
   - **Network Adapter**: Bridged, **Connected**, *Connect at power on*, *Replicate…* **unticked**.
   - **Network Adapter 2**: NAT, **Connected**, *Connect at power on*.
   - **Memory**: 8 GB on a 16 GB PC (4 GB minimum).
4. **Power on**. When asked, choose **I Copied It**.

### C3. Give it this PC's number

Log in on the VMware console (`rivan` / `C1sc0123`), change `M`, and paste:

```bash
M=1        # ← this PC's number
OLD=12     # the master's number

sudo hostnamectl set-hostname rivan-$M
sudo sed -i "s/^127\.0\.1\.1 .*/127.0.1.1 rivan-$M/" /etc/hosts
sudo sed -i -e "s/10\.$OLD\.1\.50/10.$M.1.50/" -e "s/10\.$OLD\.1\.4$/10.$M.1.4/" /etc/netplan/60-rivan.yaml
sudo netplan apply

sed -i -e "s/10\.$OLD\.1\.50/10.$M.1.50/g" -e "s/monitor $OLD/monitor $M/" ~/rivan.env
cp ~/rivan.env ~/Rivan-Management-Console/.env
cd ~/Rivan-Management-Console && docker compose up -d

sudo rm -f /etc/machine-id && sudo systemd-machine-id-setup
sudo reboot
```

### C4. Check

After the reboot (wait about 1 minute):

```bash
hostname                                              # rivan-1
ip -br a                                              # ens33 10.1.1.50/24, ens34 a NAT address
ping -c 2 8.8.8.8                                     # internet
cd ~/Rivan-Management-Console && docker compose ps    # services running
```

On the PC: open `http://<nat-ip>` (the `ens34` address). The console's sign-in page must load.
Write the PC number and the NAT address on the monitor.

### C5. Record

| PC `m` | Host name | `ens33` | `ens34` (NAT, students use this) | VMnet8 IP (`ipconfig`, for "my IP/32") | Checked |
|---|---|---|---|---|---|
| 1 | rivan-1 | 10.1.1.50 | | | |
| 2 | rivan-2 | 10.2.1.50 | | | |
| 3 | rivan-3 | 10.3.1.50 | | | |
| 4 | rivan-4 | 10.4.1.50 | | | |
| 5 | rivan-5 | 10.5.1.50 | | | |
| 6 | rivan-6 | 10.6.1.50 | | | |
| 7 | rivan-7 | 10.7.1.50 | | | |
| 8 | rivan-8 | 10.8.1.50 | | | |
| 9 | rivan-9 | 10.9.1.50 | | | |
| 10 | rivan-10 | 10.10.1.50 | | | |
| 11 | rivan-11 | 10.11.1.50 | | | |
| 12 | rivan-12 | 10.12.1.50 | | | |

Every PC must have its **own** number. Two VMs with the same `m` fight over the same address.

---

## Part D. Students, daily use, troubleshooting

### D1. What students need to know

| Day 1 says | Student uses |
|---|---|
| `http://10.m.1.50` (console) | `http://<nat-ip>` |
| `http://10.m.1.50:8025` (Mailpit) | `http://<nat-ip>:8025` |
| SecureCRT to `10.m.1.50` | `<nat-ip>`, port 22 |
| `ssh -i key.pem ubuntu@10.m.1.50 -p 22xxx` | `ssh -i key.pem ubuntu@<nat-ip> -p 22xxx` |
| Security group SSH "from my IP/32" | the PC's **VMnet8** address from `ipconfig` (*VMware Network Adapter VMnet8*), e.g. `192.168.150.1/32` |

The console keeps **showing** `10.m.1.50`; keep the port it shows and swap in the NAT address.

### D2. Turning it off and on

- **Off:** `sudo poweroff`, then close VMware. Never *Suspend*, never close VMware with the VM running.
- **On:** power on and wait about 1 minute. The console, EC2 instances and RDS databases start by
  themselves; nothing to type.
- **Console doesn't open:** `cd ~/Rivan-Management-Console && docker compose up -d`.
- Everything is kept: accounts, VPCs, instances, databases, buckets, files. Only open RivanShell
  sessions close; open a new one.

### D3. Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| *Cannot open the disk … or one of the snapshot disks* | The files are locked (zipped while open, or WinRAR/another program has them open) | Close the other program; delete `Rivan-Console.vmx.lck` with VMware closed; re-zip a powered-off VM |
| `ens33` **DOWN** / NO-CARRIER | Adapter not connected, *Replicate* ticked, VMnet0 on *Automatic*, or the PC's cable is out | C1 and C2 step 3 |
| `ens33` UP but no address | Network file not applied | `sudo netplan apply` |
| `ens34` shows `10.m.1.50`, no internet | `rivan-configure.sh` was run again | Redo the network fix in A5 with this PC's `M` |
| No internet, `ens34` has no address | Adapter 2 not NAT / not connected | VM → Settings → Network Adapter 2: NAT, Connected; `sudo netplan apply` |
| Can't SSH or browse to `10.m.1.50` from the PC | Expected: Windows has no address on that network | Use the NAT address |
| Can't SSH to the NAT address | Wrong address, or SSH key warning | `ip -br a` in the VM; accept the new host key (copied VMs) |
| Console page doesn't load | Containers not up yet | Wait 1 minute; `docker compose ps`; `docker compose up -d` |
| Two PCs keep dropping | Same `m` on both | C3 with a unique number |
| `ping 10.m.1.4` fails | The classroom router/switch has no gateway for that network | Doesn't affect Day 1 (everything runs inside the VM); only PC-to-PC traffic needs it |
| *permission denied … docker.sock* | Logged in before the docker group applied | `exit` and log in again |
