# Classroom switch setup (Catalyst 3560, RIVAN-CORE)

The Catalyst 3560 is the gateway for the classroom LAN ("Tunay na LAN"). It answers on `10.m.1.4`
for every PC `m` (1 to 12) and routes between the PCs, so every VM can reach every other VM, the
instructor laptop, and the phones (through the laptop, see [classroom_network.md](classroom_network.md)).

The switch carries **only the lab traffic**. Internet doesn't go through it: each VM has a second
network adapter (VMware **NAT**) that gets internet from its own PC's Wi-Fi. See [conf.md](conf.md).

Do this **once**, on the switch, from the instructor laptop. Students don't touch the switch.

```
            Catalyst 3560 RIVAN-CORE  = gateway 10.1.1.4 … 10.12.1.4   (lab LAN only)
          │          │            │                │
   Instructor      PC1    …     PC12        (any port 1 to 12)
   10.12.1.10
                  VM adapter 1 (Bridged)  10.m.1.50   ── classroom LAN, via the switch
                  VM adapter 2 (NAT)      DHCP        ── internet, via that PC's Wi-Fi
```

| Item | Value |
|---|---|
| Switch | Catalyst 3560 PoE-12, host name `RIVAN-CORE` |
| Gateway for PC `m` | `10.m.1.4` (all on VLAN 1) |
| PCs | 1 to 12 |
| Internet | not through the switch: each VM's NAT adapter |
| Passwords | enable `C1sc0123`, telnet `C1sc0123` |
| Ports | FastEthernet 0/1 to 0/12, any PC in any port |

---

## 1. Connect to the console

You need a **USB-to-RJ45 console cable**, or the blue **rollover cable (RJ45 → DB9) plus a
USB-to-serial adapter**. Plug the RJ45 end into the port labelled **CONSOLE** (not ports 1 to 12).

1. Plug the USB end into the laptop.
2. Open **Device Manager → Ports (COM & LPT)**. Note the new port, for example
   *USB Serial Port (COM3)*.
   - **COM1** ("Communications Port") is the laptop's built-in port. It is **not** the cable.
   - Nothing new appears? The cable isn't detected or the driver is missing. Check
     *Other devices* for a yellow mark and install the driver for that chip (Prolific, Silicon Labs
     CP210x, FTDI or CH340).
3. **SecureCRT → File → Quick Connect**:

   | Field | Value |
   |---|---|
   | Protocol | `Serial` |
   | Port | the new COM port (e.g. `COM3`) |
   | Baud rate | `9600` |
   | Data bits / Parity / Stop bits | `8` / `None` / `1` |
   | Flow control | **untick** RTS/CTS, DTR/DSR and XON/XOFF |

4. **Connect**, then press **Enter** 2 to 3 times.

If it shows *Would you like to enter the initial configuration dialog? [yes/no]:* type **`no`**
and press Enter. Press Enter again until you see `Switch>`.

| Screen | Fix |
|---|---|
| Stays black after pressing Enter | Wrong COM port (COM1), RJ45 not in **CONSOLE**, or flow control ticked |
| Random characters | Baud rate isn't `9600` |
| `--More--` / boot messages scrolling | The switch is still starting; wait for `Switch>` |

---

## 2. Paste the configuration

> **Paste in parts.** At 9600 baud the console can drop lines when a long block arrives at once.
> Paste one block, wait for the prompt to come back, then paste the next.
> (Or set **Options → Session Options → Terminal → Emulation → Advanced → Line send delay**
> to `50` ms, then you can paste everything in one go.)

### Block 1: name, passwords, routing

```
enable
configure terminal
hostname RIVAN-CORE
no ip domain-lookup
enable secret C1sc0123
ip routing
```

### Block 2: one gateway for each PC (VLAN 1)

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

### Block 3: the 12 PC ports

```
interface range fastEthernet 0/1 - 12
 switchport mode access
 spanning-tree portfast
 no shutdown
exit
```

### Block 4: console, remote login, save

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

`write memory` must answer `[OK]`. Without it, the switch forgets everything at the next reboot.

### What each part does

| Command | Why |
|---|---|
| `ip routing` | Turns the switch into a router, so PC 1's network can reach PC 2's network |
| `ip address 10.m.1.4 … secondary` | One gateway address per PC network, all on the same wire (VLAN 1) |
| `no ip redirects` | Stops the switch telling PCs to "go direct" to another subnet, which they can't |
| `spanning-tree portfast` | A PC's port comes up at once instead of waiting about 30 seconds |
| `logging synchronous` | Switch messages don't cut through what you're typing |
| `line vty 0 4` | Lets you log in later over the network: `telnet 10.12.1.4` |

There is **no default route** on purpose: the switch only knows the classroom networks, and
internet traffic never comes to it.

---

## 3. Check it on the switch

Plug the instructor laptop's wired cable (TUNAY) into any port 1 to 12, then:

```
show ip interface brief
show running-config interface vlan 1
ping 10.12.1.10
```

| You want to see | If not |
|---|---|
| `Vlan1 … up  up` | `interface vlan 1` → `no shutdown`. At least one port with a cable must be connected |
| All 12 addresses (`10.1.1.4` to `10.12.1.4`) on Vlan1 | Re-paste Block 2 |
| `ping 10.12.1.10` → `!!!!!` | The laptop's cable is unplugged or not in ports 1 to 12 |
| `% Invalid input` on `interface range fastEthernet 0/1 - 12` | Your ports have other names: run `show ip interface brief` and use the names it lists |

---

## 4. Check it from the instructor laptop and the VMs

On the laptop (PowerShell):

```powershell
ping 10.12.1.4        # the switch, from the laptop's own network
ping 10.1.1.4         # another PC's gateway: proves routing works
telnet 10.12.1.4      # optional: password C1sc0123
```

From any student VM, after [conf.md](conf.md):

```bash
ping -c 3 10.m.1.4        # its own gateway (the switch)
ping -c 3 10.12.1.10      # the instructor laptop
ping -c 3 10.1.1.50       # another PC's VM
ping -c 3 8.8.8.8         # internet, through the VM's NAT adapter (not the switch)
```

---

## Start over

To wipe the switch back to factory settings (asks to confirm, then reboots):

```
enable
write erase
delete flash:vlan.dat
reload
```

Answer **`no`** if it asks to save the configuration, then **confirm** the reload. Then do Part 2
again.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| SecureCRT stays black | Wrong COM port, cable in the wrong port, or flow control on | Part 1 |
| Laptop can't ping `10.12.1.4` | Laptop cable not in ports 1 to 12, or Vlan1 down | `show ip interface brief` on the switch |
| VM can ping its gateway but not other VMs | `ip routing` missing | `configure terminal` → `ip routing` → `end` → `write memory` |
| VM can't ping its gateway `10.m.1.4` | VM adapter 1 not bridged to TUNAY, or wrong `M` | VMnet0 → TUNAY ([classroom_network.md](classroom_network.md) Part 3); `ip -br a` on the VM |
| VMs reach each other but not the internet | The VM's NAT adapter is missing or disconnected | [conf.md](conf.md) 1.8: add adapter 2 = NAT, Connected |
| A PC's port takes 30 seconds to work | PortFast missing | Re-paste Block 3 |
| Config is gone after a reboot | `write memory` wasn't run | Paste Part 2 again and finish with `write memory` |
| `Password:` at `enable` and you don't know it | The switch was set up before | Ask whoever set it up, or do a password recovery |
