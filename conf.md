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
| Classroom gateway | `10.m.1.4` (the switch, [switch_setup.md](switch_setup.md)) | `10.1.1.4` |
| DNS | `8.8.8.8, 1.1.1.1` | same |
| VM adapter 1 | **Bridged** to Tunay na LAN: `10.m.1.50`, classroom only | same |
| VM adapter 2 | **NAT**: address from VMware (DHCP), internet through the PC's Wi-Fi | same |
| Login | user **`rivan`**, password **`C1sc0123`** | same |
| Host name | `rivan-m` | `rivan-1` |
| Console | `http://10.m.1.50` | `http://10.1.1.50` |
| Verification emails (Mailpit) | `http://10.m.1.50:8025` | `http://10.1.1.50:8025` |

**Time:** about 90 minutes. Ubuntu takes about 15 minutes to install, the scripts about 15 minutes, and the first console build 20 to 40 minutes, depending on the internet speed.

```
 Student PC (monitor m)                                   Other PCs, instructor
 ┌───────────────────────────────────────────────┐              ▲
 │ Windows                                       │              │
 │  ├ SecureCRT ──ssh──┐                          │      switch RIVAN-CORE
 │  ├ Browser ──http───┤                          │      gateway 10.m.1.4
 │  └ VMware Workstation                          │              │
 │      └ Rivan-Lab-m (Ubuntu 24.04)              │              │
 │          adapter 1  10.m.1.50 ◀────────────────┼── "Tunay na LAN" (Bridged)
 │          adapter 2  DHCP ──── VMware NAT ── PC's Wi-Fi ──▶ Internet
 │          Docker: Rivan Console                 │
 └───────────────────────────────────────────────┘
```

Two adapters, two jobs: **Bridged** puts the VM on the classroom LAN at `10.m.1.50` (other VMs,
the instructor, phones); **NAT** gives it internet through its own PC's connection. The switch
never carries internet traffic.

---

## 0. Instructor prep (the day before)

Do this once on every PC.

- [ ] **VMware Workstation 17** (Pro or Player) and **SecureCRT** are installed.
- [ ] **The Ubuntu Server ISO is in `Downloads`.** Use `ubuntu-24.04.5-live-server-amd64.iso` (about 4 GB). Copying it from a USB drive is much faster than 30 people downloading it.
- [ ] **The PC's wired network adapter is named "Tunay na LAN".** Check it in *Control Panel → Network and Sharing Center → Change adapter settings*, and rename it there if needed.
- [ ] **VMware bridges to "Tunay na LAN".** Open *Virtual Network Editor → Change Settings* (approve the admin prompt) and select **VMnet0**. Set **Bridged to** to the adapter named "Tunay na LAN" (on the instructor laptop it's called **TUNAY**, Intel I219-LM), not *Automatic*, then **Apply → OK**. *Automatic* can pick Wi-Fi or a VPN adapter, and then `10.m.1.50` won't reach the switch.
- [ ] **Optional: the PC's wired adapter has `10.m.1.10`.** Skip this to leave Windows untouched: the PC then opens its own VM at the VM's **NAT address** (`ip -br a` in the VM), as in [complete_setup.md](complete_setup.md). With it, the PC can also use `10.m.1.50`. **No gateway**: the PC's Wi-Fi stays its internet. In **PowerShell as Administrator**, change `$m` to the PC's number and paste:

  ```powershell
  $m = 1                          # this PC's monitor number
  $nic = 'Tunay na LAN'           # the wired adapter's name
  Set-NetIPInterface -InterfaceAlias $nic -Dhcp Disabled
  Get-NetIPAddress -InterfaceAlias $nic -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
  New-NetIPAddress -InterfaceAlias $nic -IPAddress "10.$m.1.10" -PrefixLength 24
  route -p add 10.0.0.0 mask 255.0.0.0 "10.$m.1.4"   # other PCs' VMs, through the switch
  ```

  Check: `ping 10.m.1.4` (the switch) replies, and Wi-Fi still has internet. Once the VM is built, `ping 10.m.1.50` replies too.
  The instructor laptop is already set up this way (`10.12.1.10`), so it counts as **PC 12**.
- [ ] **The switch answers on `10.m.1.4` for every monitor number.** Set it up once with [switch_setup.md](switch_setup.md). From one PC, `ping 10.1.1.4` should reply.
- [ ] **Every PC has internet of its own** (Wi-Fi). The VM's NAT adapter uses it.
- [ ] **VMware NAT (VMnet8) works.** *Virtual Network Editor → VMnet8* is type **NAT** with **Use local DHCP service** ticked (the default). Don't change its subnet.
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

**1.8 Network Adapter (adapter 1, the classroom LAN):** choose **Bridged: Connected directly to the physical network**. Leave *Replicate physical network connection state* unticked.

![Network adapter: Bridged](img/setup/10-hw-network-bridged.png)

**1.8b Add a second Network Adapter (adapter 2, the internet):** click **Add… → Network Adapter → Finish**. Select the new **Network Adapter 2** and choose **NAT: Used to share the host's IP address**. Tick **Connect at power on**.

| Adapter | Type | Job |
|---|---|---|
| Network Adapter | **Bridged** | Classroom LAN: `10.m.1.50`, other VMs, the instructor, phones |
| Network Adapter 2 | **NAT** | Internet, through this PC's Wi-Fi |

> **Ask:** "Why two adapters?" Bridged makes the VM a real computer on the classroom LAN with its own address, so browsers, SecureCRT and other VMs reach it at `10.m.1.50`. But the classroom switch has no internet. NAT borrows the PC's own internet connection, hidden behind the PC's address. One adapter for each job.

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

**2.4 Network.** The installer lists **two** adapters (the names can differ, for example `ens33` and `ens37`):

| Adapter | Shows | Which one it is |
|---|---|---|
| first (e.g. `ens33`) | *autoconfiguration failed* | **Bridged**: the classroom LAN has no DHCP. Expected |
| second (e.g. `ens37`) | `DHCPv4 192.168.x.x/24` or `208.8.8.x/24` | **NAT**: it already has internet. Leave it as it is |

The screenshot below shows only `ens33`; yours shows both. Select the one with **autoconfiguration failed** → **Edit IPv4**.

![Network list](img/setup/14-install-network.png)

**2.5** Set **IPv4 Method: Manual** and fill in:

| Field | Value | m = 1 |
|---|---|---|
| Subnet | `10.m.1.0/24` | `10.1.1.0/24` |
| Address | `10.m.1.50` | `10.1.1.50` |
| Gateway | **leave empty** | |
| Name servers | `8.8.8.8,1.1.1.1` | same |

Then choose **Save**.

> **Leave Gateway empty.** The internet comes from the NAT adapter. A gateway here would send
> internet traffic to the switch, which has none. The configure script (Part 7) adds the classroom
> route to the switch later.

![IPv4 manual](img/setup/15-install-ipv4.png)

> **Common mistake:** typing the host address in **Subnet** (`10.1.1.50/24`). The installer refuses it with *has host bits set*. The subnet is the network (`.0`), not the host.
>
> ![Host bits set](img/setup/15b-install-ipv4-mistake.png)

**2.6** The Bridged adapter now shows **static 10.m.1.50/24**, and the NAT adapter still shows its DHCP address. Choose **Done**.

![Network done](img/setup/16-install-network-done.png)

**2.7 Proxy:** leave it empty and choose **Done**. **Mirror:** wait until the mirror test passes, then choose **Done**. If the test fails, the VM has no internet: the NAT adapter has no DHCP address (go back and check it), or the PC itself has no internet.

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

## 3. Check the network from the VM

Run these in the **VMware console**, the black VM window:

```bash
ip -br a              # two adapters: one with 10.m.1.50/24, one with a DHCP address (NAT)
ip route              # "default via ..." must point at the NAT side, not 10.m.1.4
ping -c 3 8.8.8.8     # the internet, through the NAT adapter
ping -c 3 google.com  # DNS works too
ping -c 3 10.m.1.4    # the classroom switch (the gateway for your PC's network)
```

![Internet check](img/setup/26-vm-internet-check.png)

*(The screenshot shows the same kind of check in SecureCRT, after Part 4, with one adapter. Yours shows two adapters in `ip -br a`. If the VM has no network, SecureCRT can't connect at all, which is why we check here first.)*

The route to the **other** PCs (`10.0.0.0/8` via the switch) is added by the configure script in
Part 7. Until then, `ping 10.1.1.50` from PC 2 doesn't work yet. That's expected.

| Result | Meaning | Fix |
|---|---|---|
| Only one adapter in `ip -br a` | Adapter 2 (NAT) is missing | Shut down the VM, add it (Part 1.8b), power on |
| No `10.m.1.50` on any adapter | The IP was typed wrong in the installer | `sudo nano /etc/netplan/50-cloud-init.yaml`, fix it, then `sudo netplan apply` |
| `8.8.8.8` fails, and `ip route` shows `default via 10.m.1.4` | A gateway was typed on the Bridged adapter | Remove the `gateway4` / `routes: - to: default` lines for that adapter in `/etc/netplan/*.yaml`, `sudo netplan apply`. The configure script also fixes it |
| `8.8.8.8` fails, no `default` route at all | The NAT adapter has no address | VM → Settings → Network Adapter 2: **NAT**, **Connected** ticked. Then `sudo netplan apply` |
| `8.8.8.8` works but `google.com` doesn't | DNS is missing | Name servers `8.8.8.8,1.1.1.1` in netplan |
| `10.m.1.4` doesn't reply | VMnet0 is bridged to the wrong adapter, the cable is out, or the switch isn't set up | Instructor prep: VMnet0 → Tunay na LAN; [switch_setup.md](switch_setup.md) |

> **Ask:** "Why check the internet and the switch separately?" They are different paths now:
> internet goes out the NAT adapter through the PC's Wi-Fi; classroom traffic goes out the Bridged
> adapter through the switch. One can work while the other is broken.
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
| Network (netplan) | **Bridged** adapter: `10.m.1.50/24`, route `10.0.0.0/8` via the switch `10.m.1.4`, DNS `8.8.8.8 1.1.1.1`. **NAT** adapter: DHCP, holds the default route (internet). It shows which adapter it picked before you answer `y` |
| Firewall (ufw) | 22 SSH, 80 console, 8025 Mailpit, 9000 S3 API, 20000-20999 RDS, 21000-21099 EKS, 22000-23999 EC2, and 3000/5000/8080 for the [Grafana lab](grafana_lab.md) |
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

## Instructor checklist

| # | Check | How |
|---|---|---|
| 1 | VM has adapter 1 Bridged (Tunay na LAN) and adapter 2 NAT, 8 GB, 40 GB | VM → Settings |
| 2 | VM IP is `10.m.1.50`, with the student's own `m` | `ip -br a` |
| 3 | Internet works | `ping -c 3 google.com` |
| 4 | SecureCRT session works | prompt `rivan@rivan-m` |
| 5 | Docker works | `docker compose ps`: the 7 services above running |
| 6 | Console opens | `http://10.m.1.50` from the Windows browser |
| 7 | Sign-up email arrives | `http://10.m.1.50:8025` |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Installer mirror test fails | No internet: the NAT adapter is missing or has no DHCP address, a gateway was typed on the Bridged adapter, or the PC has no internet | Back to the network step: the NAT adapter must show a DHCP address and the Bridged one no gateway (Part 2.4–2.5). Check the PC's own Wi-Fi |
| VM has internet but can't reach other PCs' VMs | The configure script hasn't run yet, or the switch isn't set up | Part 7 adds the route to the switch; [switch_setup.md](switch_setup.md) |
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
