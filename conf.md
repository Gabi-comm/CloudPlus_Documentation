# Rivan Lab Server Setup (instructor guide)

Use this guide to walk students through building their own **Rivan Console lab server** on their classroom PC. They do it before Day 1's topology lab.

By the end, every PC runs an Ubuntu VM at **`10.m.1.50`**, where **`m` is the PC's monitor number**. Students open the console in a browser at `http://10.m.1.50`.

The students mostly click through VMware and SecureCRT. They type only a few commands, and two scripts do the rest.

> The screenshots come from a test PC set up as **monitor 1** (`10.1.1.50`). Students on other PCs see their own number in place of the `1`.
>
> Setting it up at home instead? Use **[homesetup.md](homesetup.md)**. After this guide, continue with **[day1_cloudinfra.md](day1_cloudinfra.md)**.

---

## At a glance

| Item | Value on PC number `m` | Example (m = 1) |
|---|---|---|
| VM name | `Rivan-Lab-m` | `Rivan-Lab-1` |
| VM IP address | `10.m.1.50/24` | `10.1.1.50/24` |
| Gateway | `10.m.1.4` | `10.1.1.4` |
| DNS | `8.8.8.8, 1.1.1.1` | same |
| VM network | Bridged to **Tunay na LAN** | same |
| Login | user **`rivan`**, password **`C1sc0123`** | same |
| Host name | `rivan-m` | `rivan-1` |
| Console | `http://10.m.1.50` | `http://10.1.1.50` |
| Verification emails (Mailpit) | `http://10.m.1.50:8025` | `http://10.1.1.50:8025` |

**Time:** about 90 minutes. Ubuntu takes about 15 minutes to install, the scripts about 15 minutes, and the first console build 20 to 40 minutes, depending on the internet speed.

```
 Student PC (monitor m)                            Internet
 ┌──────────────────────────────────────────┐          ▲
 │ Windows                                  │          │
 │  ├ SecureCRT ──ssh──┐                     │          │
 │  ├ Browser ──http───┤                     │          │
 │  └ VMware Workstation                     │   router 10.m.1.4
 │      └ Rivan-Lab-m (Ubuntu 24.04) ◀───────┼── "Tunay na LAN" (bridged)
 │          10.m.1.50                        │
 │          Docker: Rivan Console            │
 └──────────────────────────────────────────┘
```

---

## 0. Instructor prep (the day before)

Do this once on every PC.

- [ ] **VMware Workstation 17** (Pro or Player) and **SecureCRT** are installed.
- [ ] **The Ubuntu Server ISO is in `Downloads`.** Use `ubuntu-24.04.5-live-server-amd64.iso` (about 4 GB). Copying it from a USB drive is much faster than 30 people downloading it.
- [ ] **The PC's wired network adapter is named "Tunay na LAN".** Check it in *Control Panel → Network and Sharing Center → Change adapter settings*, and rename it there if needed.
- [ ] **VMware bridges to "Tunay na LAN".** Open *Virtual Network Editor → Change Settings* (approve the admin prompt) and select **VMnet0**. Set **Bridged to** to the adapter named "Tunay na LAN", not *Automatic*, then **Apply → OK**. *Automatic* can pick Wi-Fi or a VPN adapter, and then `10.m.1.50` won't reach the router.
- [ ] **The router answers on `10.m.1.4` for every monitor number.** From one PC, `ping 10.1.1.4` should reply.
- [ ] **The PC has enough capacity.** It needs 16 GB RAM (8 GB goes to the VM; 4 GB works but builds slowly) and 60 GB of free disk.
- [ ] **Virtualization is on.** VT-x/AMD-V must be enabled in the BIOS.
- [ ] **The scripts download.** From any PC, opening `https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-install.sh` in a browser should show the script text.

> **Talk point before starting:** "Today you'll build the cloud you'll use all week. AWS runs on real servers in real data centers; ours runs on a VM on your PC. Your monitor number becomes your network: the `m` in 10.**m**.1.50."

---

## 1. Create the virtual machine (VMware)

**1.1** Open **VMware Workstation → File → New Virtual Machine** (Ctrl+N), choose **Typical**, then **Next**.

![New VM wizard: Typical](img/setup/03-new-vm-typical.png)

**1.2** Choose **Installer disc image file (iso)**, then **Browse…** to the Ubuntu ISO in Downloads. VMware should say *Ubuntu 64-bit Server 24.04.5 detected*. Click **Next**.

![Choose the ISO](img/setup/04-new-vm-iso.png)

**1.3** Set the name to **`Rivan-Lab-m`** (your monitor number), for example `Rivan-Lab-1`. Keep the default location and click **Next**.

![Name the VM](img/setup/05-new-vm-name.png)

**1.4** Set the disk size to **40 GB**, keep **Split virtual disk into multiple files**, and click **Next**.

![Disk 40 GB](img/setup/06-new-vm-disk.png)

**1.5** On the summary page, **untick *Power on this virtual machine after creation*** and click **Customize Hardware…**.

![Ready to create](img/setup/07-new-vm-ready.png)

### Virtual machine settings (Customize Hardware)

**1.6 Memory:** **8192 MB** on a 16 GB PC, or **4096 MB** minimum.

![Memory](img/setup/08-hw-memory.png)

**1.7 Processors:** **4** in total (for example 2 processors × 2 cores) if the PC has 8 or more threads, otherwise 2.

![Processors](img/setup/09-hw-cpu.png)

**1.8 Network Adapter:** choose **Bridged: Connected directly to the physical network**. Leave *Replicate physical network connection state* unticked.

![Network adapter: Bridged](img/setup/10-hw-network-bridged.png)

> **Ask:** "Why bridged and not NAT?" With bridged, the VM is a real computer on the LAN with its own address, so the browser and SecureCRT reach it at `10.m.1.50`. With NAT it would hide behind the PC's address.

**1.9** Click **Close**, then **Finish**. Select the new VM and click **Power on this virtual machine**.

---

## 2. Install Ubuntu Server

The installer is keyboard-only:
- **↑ ↓** and **Tab** move between items.
- **Enter** selects.
- **Space** ticks a box.
- **Ctrl+Alt** releases the mouse back to Windows.

Click inside the VM window first.

**2.1** At the boot menu, choose **Try or Install Ubuntu Server**. It starts by itself after a few seconds.

![GRUB](img/setup/11-boot-grub.png)

**2.2** Choose **English**. If the installer offers an update, choose **Continue without updating**.

![Language](img/setup/12-install-language.png)

**2.3** Choose keyboard **English (US)**, then **Done**. On the next screen keep **Ubuntu Server** and choose **Done**.

![Keyboard](img/setup/13-install-keyboard.png)

**2.4 Network.** `ens33` shows *autoconfiguration failed* because the classroom LAN has no DHCP. This is expected. Select **ens33 → Edit IPv4**.

![Network list](img/setup/14-install-network.png)

**2.5** Set **IPv4 Method: Manual** and fill in:

| Field | Value | m = 1 |
|---|---|---|
| Subnet | `10.m.1.0/24` | `10.1.1.0/24` |
| Address | `10.m.1.50` | `10.1.1.50` |
| Gateway | `10.m.1.4` | `10.1.1.4` |
| Name servers | `8.8.8.8,1.1.1.1` | same |

Then choose **Save**.

![IPv4 manual](img/setup/15-install-ipv4.png)

> **Common mistake:** typing the host address in **Subnet** (`10.1.1.50/24`). The installer refuses it with *has host bits set*. The subnet is the network (`.0`), not the host.
>
> ![Host bits set](img/setup/15b-install-ipv4-mistake.png)

**2.6** `ens33` now shows **static 10.m.1.50/24**. Choose **Done**.

![Network done](img/setup/16-install-network-done.png)

**2.7 Proxy:** leave it empty and choose **Done**. **Mirror:** wait until the mirror test passes, then choose **Done**. If the test fails, the VM has no internet: go back and check the gateway.

![Mirror](img/setup/17-install-mirror.png)

**2.8 Storage:** choose **Use an entire disk**, and **untick *Set up this disk as an LVM group***. Choose **Done**, check the summary (`/` should be about 40 GB), then **Done → Continue**.

![Storage](img/setup/18-install-storage.png)
![Storage summary](img/setup/19-install-storage-summary.png)

> Why untick LVM? With LVM, Ubuntu uses only about half the disk by default, and Docker images fill it fast.

**2.9 Profile:**

| Field | Value |
|---|---|
| Your name | `Rivan` |
| Your server's name | `rivan-m` (e.g. `rivan-1`) |
| Pick a username | `rivan` |
| Choose a password | `C1sc0123` |
| Confirm your password | `C1sc0123` |

![Profile](img/setup/20-install-profile.png)

**2.10 Ubuntu Pro:** choose **Skip for now → Continue**.

**2.11 SSH:** tick **[X] Install OpenSSH server** (Space), then choose **Done**.

![SSH](img/setup/21-install-ssh.png)

**2.12 Featured snaps:** **don't tick anything**, especially not *docker*, because the script installs the right Docker. Choose **Done**.

![Snaps](img/setup/22-install-snaps.png)

**2.13** Wait for the install to finish (about 10 minutes).

![Installing](img/setup/23-install-progress.png)

**2.14** When it says **Installation complete!**, choose **Reboot Now**. If it says *Please remove the installation medium*, press **Enter**.

![Reboot now](img/setup/24-install-reboot.png)

**2.15** Log in at the `rivan-m login:` prompt as **`rivan`** with password **`C1sc0123`**. The password doesn't show while you type.

**Checkpoint 1:** the student is logged in on the VM console.

---

## 3. Check the internet from the VM

Run these in the **VMware console**, the black VM window:

```bash
ip -br a              # ens33 must show 10.m.1.50/24
ping -c 3 10.m.1.4    # the gateway (router)
ping -c 3 8.8.8.8     # the internet, by IP address
ping -c 3 google.com  # DNS works too
```

![Internet check](img/setup/26-vm-internet-check.png)

*(The screenshot shows the same commands in SecureCRT, after Part 4. The output is identical in the VMware console. If the VM has no network, SecureCRT can't connect at all, which is why we check here first.)*

| Result | Meaning | Fix |
|---|---|---|
| `ens33` has no `10.m.1.50` | The IP was typed wrong in the installer | `sudo nano /etc/netplan/50-cloud-init.yaml`, fix it, then `sudo netplan apply` |
| Gateway doesn't reply | VMnet0 is bridged to the wrong adapter, or the cable is out | Instructor prep: VMnet0 → Tunay na LAN |
| Gateway still doesn't reply, and `ping 10.m.1.4` from **Windows** fails too | The classroom router isn't there (not cabled, switched off, or removed) | Use VMware NAT for internet: [3.1](#31-no-classroom-router-internet-through-vmware-nat) |
| `8.8.8.8` works but `google.com` doesn't | DNS is missing | Name servers `8.8.8.8,1.1.1.1` in netplan |

### 3.1 No classroom router? Internet through VMware NAT

If `10.m.1.4` doesn't answer, the VM can still reach the internet through the PC's own connection (Wi-Fi or another LAN). VMware's **NAT** network (VMnet8) shares it. The VM keeps `10.m.1.50` and gets a **second** address on the NAT network.

```
 VM ens33 ──┬── 10.m.1.50/24      lab address (kept)
            └── <nat>.50/24       NAT address, default route → <nat>.2 → PC's Wi-Fi → internet
```

**1. Read the NAT network's numbers on Windows.** VMware → **Edit → Virtual Network Editor → VMnet8**: note the **Subnet IP**, then **NAT Settings…** and note the **Gateway IP** (almost always `.2`). Don't change them. Or, in PowerShell:

```powershell
ipconfig        # "VMware Network Adapter VMnet8": IPv4 Address is <nat>.1 (the PC's side)
```

The examples below use this classroom PC's VMnet8, `208.8.8.0/24` with gateway `208.8.8.2`. Use your own numbers.

**2. Switch the VM to NAT.** **VM → Settings → Network Adapter → NAT**, tick **Connected** and **Connect at power on**, then **OK**. Closing the window with the X discards the change.

**3. Rewrite netplan** on the VM console. Run the commands one line at a time: pasting a long block into the VMware console can add blank lines or cut commands short.

```bash
sudo nano /etc/netplan/60-rivan.yaml
```

```yaml
network:
  version: 2
  ethernets:
    ens33:
      dhcp4: false
      addresses: [10.m.1.50/24, 208.8.8.50/24]   # lab address + NAT address
      routes:
        - to: default
          via: 208.8.8.2                         # VMnet8 NAT gateway, not 10.m.1.4
      nameservers:
        addresses: [208.8.8.2, 8.8.8.8]
```

Only **one** file in `/etc/netplan/` may configure `ens33`. Netplan merges every file, so a leftover file brings the old `10.m.1.4` route back:

```bash
ls /etc/netplan/                                                  # keep only 60-rivan.yaml
sudo mv /etc/netplan/50-cloud-init.yaml /root/ 2>/dev/null        # if it exists
sudo chmod 600 /etc/netplan/60-rivan.yaml
sudo ip addr flush dev ens33        # drops old addresses; the SSH session freezes, use the VMware console
sudo netplan apply
```

**4. Check it.**

```bash
ip -br a              # ens33: 10.m.1.50/24 208.8.8.50/24
ping -c 3 208.8.8.2   # NAT gateway
ping -c 3 8.8.8.8     # internet
ping -c 3 google.com  # DNS
```

From now on, open the VM from Windows at **`http://208.8.8.50`** and SSH to `208.8.8.50`. Windows has no route to `10.m.1.50` while the VM is on NAT.

| Symptom | Cause | Fix |
|---|---|---|
| Pings come **from `10.m.1.50`**, *Destination Host Unreachable* | The netplan change didn't apply, or an old file still sets `10.m.1.4` | `sudo cat /etc/netplan/*.yaml`, keep one file, `sudo ip addr flush dev ens33`, `sudo netplan apply` |
| `cat: /etc/netplan/...: Permission denied` | The files are root-only | `sudo cat /etc/netplan/*.yaml` |
| Pings come **from `208.8.8.50`**, *Destination Host Unreachable* | The VM's adapter isn't on VMnet8, or it's not connected | VM → Settings → Network Adapter: **NAT**, **Connected** ticked, **OK** |
| Adapter is NAT and connected, `208.8.8.2` still doesn't answer | VMware's NAT switch is stuck | Restart the PC. Still broken: Virtual Network Editor → **Change Settings** → VMnet8 → untick *Connect a host virtual adapter* → **Apply**, tick it → **Apply**. **Never** click *Restore Defaults*: it deletes the custom VMnets. |
| `rivan-configure.sh` was run again and NAT stopped working | The script rewrites `60-rivan.yaml` with gateway `10.m.1.4` | Redo step 3 |

When the classroom router is back, switch the adapter to **Bridged** again and run `sudo bash rivan-configure.sh` to restore the normal `10.m.1.50` setup.

> **Ask:** "Why ping the gateway first, then an IP, then a name?" Each test checks one more layer: the LAN, then routing to the internet, then DNS.

---

## 4. Connect with SecureCRT

From here on, students work in SecureCRT. Copy and paste is easier there, and it's how admins really work.

**4.1** In SecureCRT, choose **File → Quick Connect** and fill in:

| Field | Value |
|---|---|
| Protocol | `SSH2` |
| Hostname | `10.m.1.50` |
| Port | `22` |
| Username | `rivan` |

Click **Connect**.

![Quick Connect](img/setup/27-securecrt-quick-connect.png)

**4.2** The first time, SecureCRT shows the server's **host key**. Choose **Accept & Save**.

![Host key](img/setup/28-securecrt-host-key.png)

> **Talk point:** the host key is the server's ID card. If it ever changes without a reason, someone may be pretending to be your server.

**4.3** Enter the password **`C1sc0123`** and tick *Save password* if you like. Check that the Username box says `rivan` (not `rivan-m`; that's the host name).

![Password](img/setup/28b-securecrt-password.png)

You land on `rivan@rivan-m:~$`.

![Logged in](img/setup/29-securecrt-logged-in.png)

> The login message says *New release '26.04.1 LTS' available*. **Don't** run `do-release-upgrade`: the lab is built and tested on 24.04.

To paste in SecureCRT, right-click, or press Shift+Insert.

**Checkpoint 2:** every student has a SecureCRT session to `10.m.1.50`.

---

## 5. Download the two setup scripts

```bash
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-install.sh
curl -fsSLO https://raw.githubusercontent.com/Gabi-comm/Rivan-Management-Console/main/scripts/lab/rivan-configure.sh
ls
```

`ls` shows `rivan-configure.sh` and `rivan-install.sh`.

![Downloaded](img/setup/30-download-scripts.png)

> **Ask:** "Would you run a script from the internet without reading it?" Have students open one with `less rivan-install.sh` (press `q` to quit). Every step is commented.

---

## 6. Script 1: install the requirements

```bash
sudo bash rivan-install.sh
```

It asks for the password (`C1sc0123`), then it:
1. checks the internet,
2. installs the base tools (`git`, `curl`, `jq`, `ufw`, …),
3. installs **Docker Engine and Docker Compose**,
4. installs **Sysbox**, which Rivan EKS needs,
5. pre-downloads the RDS database images (MySQL, MariaDB, PostgreSQL).

It takes 5 to 15 minutes; step 5/6 (about 1.5 GB of database images) is the longest. **Don't press keys while it runs**: anything you type shows up on screen and is sent to the next prompt. It ends with **"Everything Rivan Console needs is installed."**

![Install script done](img/setup/31-install-script-done.png)

---

## 7. Script 2: the configuration (change `m` first!)

**7.1** Open the script:

```bash
nano rivan-configure.sh
```

**7.2** Near the top, change **`M=0`** to your monitor number, for example `M=1` or `M=17`:

![Edit M in nano](img/setup/32-configure-edit-m.png)

To save in nano, press **Ctrl+O**, then **Enter**, then **Ctrl+X**.

**7.3** Run it:

```bash
sudo bash rivan-configure.sh
```

It shows your settings and asks **`Is this right? [y/N]`**. Check the IP, then type **`y`**.

![Configure script](img/setup/33-configure-script.png)

The script:

| Step | What it sets |
|---|---|
| Host name | `rivan-m` |
| Static IP | `10.m.1.50/24`, gateway `10.m.1.4`, DNS `8.8.8.8 1.1.1.1` (netplan) |
| Firewall (ufw) | 22 SSH, 80 console, 8025 Mailpit, 9000 S3 API, 20000-20999 RDS, 21000-21099 EKS, 22000-23999 EC2 |
| `~/rivan.env` | Every Rivan Console setting, with new random secrets, and this PC's IP as the address shown on the console pages |

If `M` is still `0`, the script stops and tells the student to edit it. If the IP changes, the SecureCRT session freezes: close it and reconnect to the new `10.m.1.50`.

---

## 8. Get Rivan Console (git clone)

```bash
git clone https://github.com/Gabi-comm/Rivan-Management-Console.git
cp ~/rivan.env ~/Rivan-Management-Console/.env
cd ~/Rivan-Management-Console
ls
```

![git clone](img/setup/34-git-clone.png)

> `.env` holds the settings and secrets that the configure script wrote. It's never committed to Git.

---

## 9. Start Rivan Console (Docker)

Log out and back in once, so `docker` works without `sudo`:

```bash
exit
```

Reconnect in SecureCRT (File → Reconnect), then run:

```bash
cd ~/Rivan-Management-Console
docker compose up -d --build
```

The first build takes **20 to 40 minutes**, because it builds the console, RivanShell and five EC2 AMI images. Good moment for a break or the VM-vs-container talk. Later starts take seconds.

![docker compose up](img/setup/35-compose-up.png)

Check it:

```bash
docker compose ps
```

These must show **running**:
- `nginx`
- `web`
- `shell-gateway`
- `rds-agent`
- `ec2-agent`
- `eks-agent`
- `mailpit`

You also see five `ec2-image-*` containers **Up**. They hold the EC2 AMI images, which is normal. `shell-image` only builds an image and stops, so it isn't in the list.

![docker compose ps](img/setup/36-compose-ps.png)

---

## 10. Open the console in the browser

On the student's PC, open **`http://10.m.1.50`** (for example `http://10.1.1.50`).

![Console in the browser](img/setup/37-console-browser.png)

1. Click **Create a Rivan account**, enter an email and an account name, and choose a password.
2. Open **Mailpit** at `http://10.m.1.50:8025` in a new tab. It's the lab's mail inbox: every e-mail the console sends lands here, whatever address you typed. Before sign-up it says *No messages in your mailbox*; after sign-up the verification e-mail appears. Open it, copy the code, and paste it into the sign-up page.

   ![Mailpit](img/setup/38-mailpit.png)

3. Sign in. The console home page opens in region **ap-southeast-1**.

**Checkpoint 3:** every student is signed in to their own console at `http://10.m.1.50`. They're ready for **[Day 1: Cloud infrastructure](day1_cloudinfra.md)**.

---

## 11. Before Day 1: fix and brief (VMs with a NAT adapter)

Use this part when the VMs have **two adapters**: adapter 1 **Bridged** (`10.m.1.50`, the classroom
LAN) and adapter 2 **NAT** (internet through the PC's own connection), and the PCs' Windows have no
`10.m.1.x` address. The whole Day 1 topology lives inside each student's own VM, so it doesn't need
the classroom router; it needs these three things right.

### 11.1 Every VM: internet on the NAT adapter (fix)

`rivan-configure.sh` expects one adapter. With two, it puts `10.m.1.50` on the **NAT** adapter
(`ens34`) and the VM loses internet. EC2 `apt-get install nginx`, the AWS CLI and Docker pulls then
fail. Check on every VM:

```bash
ip -br a            # ens33 10.m.1.50/24, ens34 a NAT address (e.g. 192.168.x.x)
ping -c 2 8.8.8.8   # must reply
```

If `ens34` shows `10.m.1.50` (or `ens33` has no IPv4), fix it on the **VMware console** (not
SecureCRT). Change `M` to the PC's number:

```bash
M=1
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

Run the two checks again. `Failed to reload network settings … Falling back to a hard restart`
from `netplan apply` is harmless.

| Problem | Fix |
|---|---|
| `ens33` is **DOWN** / NO-CARRIER | VM → Settings → Network Adapter: **Connected**, untick *Replicate physical network connection state*. Virtual Network Editor → VMnet0 → **Bridged to** the PC's wired adapter (not *Automatic*). PC cable plugged in |
| `ens33` UP but no address | `sudo netplan apply` again |
| Copied VM still says `rivan-12` | Rename it: [11.5](#115-copied-vms-rename-each-one) |

### 11.2 Students use the VM's NAT address (brief)

The student's PC reaches its own VM only at the **NAT address** (`ens34` in `ip -br a`), not at
`10.m.1.50`. Write it on the monitor. Everywhere Day 1 says `10.m.1.50`, the student types the NAT
address instead:

| Day 1 says | Student uses |
|---|---|
| Console `http://10.m.1.50` | `http://<nat-ip>` |
| Mailpit `http://10.m.1.50:8025` | `http://<nat-ip>:8025` |
| SecureCRT to the VM `10.m.1.50` | `<nat-ip>`, port 22 |
| EC2 SSH `ssh -i student<m>-key.pem ubuntu@10.m.1.50 -p 22xxx` | `ssh -i student<m>-key.pem ubuntu@<nat-ip> -p 22xxx` |
| EC2 website `http://10.m.1.50:22yyy` | `http://<nat-ip>:22yyy` |

The console keeps **showing** `10.m.1.50` as the instance's public address and on the sign-up
page's Mailpit link. That's expected: keep the port it shows and swap in the NAT address.

> If the NAT address changes (after a long shutdown), check `ip -br a` again.

### 11.3 "SSH 22 from my IP/32" (brief)

The console has no *My IP* button, and the student's "my IP" is **not** their Wi-Fi address. The EC2
instance sees the SSH connection coming from the PC's **VMware NAT adapter**:

```powershell
ipconfig      # "Ethernet adapter VMware Network Adapter VMnet8" → IPv4 Address, e.g. 192.168.150.1
```

In **web-sg**, the SSH rule's source is that address with `/32`, e.g. `192.168.150.1/32`.

If SSH to the instance times out, add `0.0.0.0/0` for port 22 for a moment. If it then works, the
`/32` address was wrong: check `ipconfig` again and fix the rule.

### 11.4 VM memory

The console, one EC2 instance and one MySQL database run at the same time in the VM. **4 GB** works
but is tight (slow builds, databases that take long to become *Available*). Give the VM **6 to
8 GB** if the PC has 16 GB: shut the VM down → VM → Settings → Memory.

### 11.5 Copied VMs: rename each one

If the VM was built once and copied (zip or OVA) to the other PCs, every copy starts as `rivan-12`
with `10.12.1.50`. When VMware asks, answer **I Copied It**. Then log in on the VMware console, set
`M` and paste:

```bash
M=1        # this PC's number

sudo hostnamectl set-hostname rivan-$M
sudo sed -i "s/^127\.0\.1\.1 .*/127.0.1.1 rivan-$M/" /etc/hosts
sudo sed -i -e "s/10\.12\.1\.50/10.$M.1.50/" -e "s/10\.12\.1\.4$/10.$M.1.4/" /etc/netplan/60-rivan.yaml
sudo netplan apply

sed -i -e "s/10\.12\.1\.50/10.$M.1.50/g" -e "s/monitor 12/monitor $M/" ~/rivan.env
cp ~/rivan.env ~/Rivan-Management-Console/.env
cd ~/Rivan-Management-Console && docker compose up -d

sudo rm -f /etc/machine-id && sudo systemd-machine-id-setup
sudo reboot
```

Then do the checks in 11.1. Accounts created on the original VM come along in every copy.

> **Zip only a powered-off VM.** Run `sudo poweroff` (not *Suspend*), close VMware, and leave out
> the `*.vmx.lck` folder. A zip made while the VM is open gives *Cannot open the disk … or one of the
> snapshot disks it depends on* on the other PC.

### 11.6 Smoke test (instructor, 10 minutes, on one VM)

Before class, run the Day 1 path once on one VM. Every line must work:

| # | Do | Works when |
|---|---|---|
| 1 | Sign up, code from Mailpit, sign in | Console home in **ap-southeast-1** |
| 2 | VPC + 3 subnets (1a public, 1a/1b private) | All three listed |
| 3 | IGW → attach → `public-rt` with `0.0.0.0/0 → igw`, associate the public subnet | Both routes **Active** |
| 4 | web-sg (22 from `<VMnet8-ip>/32`, 80 from `0.0.0.0/0`), db-sg (3306 from **web-sg**) | Rules saved |
| 5 | Key pair, launch the web instance: Ubuntu 24.04, t3.micro, public subnet, public IP on | **Running**, port 22xxx shown |
| 6 | `ssh -i key.pem ubuntu@<nat-ip> -p 22xxx`, then `sudo apt-get update` | Logged in, apt downloads |
| 7 | DB subnet group + MySQL 8.4 db.t3.micro, Public access **No**, db-sg | **Available** |
| 8 | From the instance: `mysql -h <endpoint> -u admin -p -e "SELECT VERSION();"` | Prints `8.4.x` |
| 9 | S3 bucket (Block public access on), upload `hello.txt` | Object listed |
| 10 | Access key, then on the instance `aws configure` and `aws s3 ls` | Bucket listed |
| 11 | VPC → Endpoints → S3 **Gateway** on `public-rt` | A `pl-… → vpce-…` route appears |

Then delete everything in the order of Day 1's *Cleanup*.

---

## Instructor checklist

| # | Check | How |
|---|---|---|
| 1 | VM uses Bridged / Tunay na LAN, 8 GB, 40 GB | VM → Settings |
| 2 | VM IP is `10.m.1.50`, with the student's own `m` | `ip -br a` |
| 3 | Internet works | `ping -c 3 google.com` |
| 4 | SecureCRT session works | prompt `rivan@rivan-m` |
| 5 | Docker works | `docker compose ps`: the 7 services above running |
| 6 | Console opens | `http://10.m.1.50` from the Windows browser |
| 7 | Sign-up email arrives | `http://10.m.1.50:8025` |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Installer mirror test fails | No internet: wrong gateway, or VMnet0 bridged to the wrong adapter | Back to the network step, check `10.m.1.4`, check the Virtual Network Editor |
| Two PCs fight over the same IP (pings drop) | Two students used the same `m` | Each PC uses its own monitor number |
| SecureCRT: *Connection timed out* | VM is off, IP is wrong, or the PC is on another network | `ip -br a` on the VM console; `ping 10.m.1.50` from Windows |
| SecureCRT: *host key changed* warning | The VM was rebuilt with the same IP | Accept the new key only if you know you rebuilt it |
| `rivan-configure.sh` says *set M* | `M=0` wasn't changed | `nano rivan-configure.sh` |
| `permission denied ... docker.sock` | Didn't log out after the install script | `exit` and reconnect |
| Build stops with *no space left on device* | The disk is too small, or LVM used half the disk | `df -h /`. Rebuild with 40 GB and no LVM, or grow the LVM volume |
| Browser can't open `http://10.m.1.50` | Console not running, or ufw blocks it | `docker compose ps`; `sudo ufw status` |
| Sign-up code never arrives | Mailpit isn't open | `http://10.m.1.50:8025` |
| Everything is slow | Only 4 GB RAM on the VM | Shut down, then VM Settings → 8 GB |

## Saving the finished VM as an OVA

When one VM is fully set up, you can export it:
1. Shut it down: `sudo poweroff`.
2. In VMware, choose **File → Export to OVF…** and save it as `Rivan-Lab.ova`.

On another PC:
1. **File → Open** the OVA and check that the network is Bridged.
2. Run `nano ~/rivan-configure.sh` and change `M`.
3. Run `sudo bash ~/rivan-configure.sh`. It keeps the existing secrets and changes the IP and host name.
4. Run `cd ~/Rivan-Management-Console && cp ~/rivan.env .env && docker compose up -d`.

See [deploy/OVA_SHARING.md](OVA_SHARING.md) for the MAC address and machine-ID details.

## Daily use: turning the VM off and on

Everything is saved on the VM's disk: the network settings, the console's accounts, and everything
students create (VPCs, EC2 instances, RDS databases, S3 buckets, files in the VM).

**Turn it off:**

```bash
sudo poweroff
```

Then close VMware. Don't close VMware or shut down the PC while the VM is running, and don't use
**Suspend**.

**Turn it on:** power on the VM in VMware and wait about **1 minute**. Nothing to type: Docker
starts at boot, and the console, the students' EC2 instances and RDS databases restart by themselves
(their firewall rules are applied again). Then open the console as usual.

**Quick check after power-on:**

```bash
ip -br a                                              # ens33 10.m.1.50, ens34 the NAT address
cd ~/Rivan-Management-Console && docker compose ps    # nginx, web, … running
```

**If the console doesn't open** (only needed after `docker compose down` or a crash):

```bash
cd ~/Rivan-Management-Console
docker compose up -d
```

> An open **RivanShell** session in the browser doesn't survive a reboot. Open a new one.
