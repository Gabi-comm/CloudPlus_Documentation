# Classroom switch setup (Catalyst 3560, RIVAN-CORE)

The Catalyst 3560 is the gateway for the whole classroom LAN ("Tunay na LAN"). It answers on
`10.m.1.4` for every PC `m` (1 to 12), routes between the PCs so every VM can reach every other
VM, and sends internet traffic to the instructor laptop (`10.12.1.10`), which shares its Wi-Fi.

Do this **once**, on the switch, from the instructor laptop. Students don't touch the switch.

```
 Internet ── Wi-Fi router 192.168.1.1
                 │ (Wi-Fi)
        Instructor laptop 192.168.1.5   (NAT: shares Wi-Fi with the LAN, Part 5)
                 │ TUNAY 10.12.1.10
        Catalyst 3560 RIVAN-CORE  = gateway 10.1.1.4 … 10.12.1.4
          │      │            │
        PC1    PC2   …      PC12
      VM 10.1.1.50 … VM 10.12.1.50
```

| Item | Value |
|---|---|
| Switch | Catalyst 3560 PoE-12, host name `RIVAN-CORE` |
| Gateway for PC `m` | `10.m.1.4` (all on VLAN 1) |
| PCs | 1 to 12 |
| Internet next hop | `10.12.1.10` (instructor laptop) |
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

### Block 3: internet through the instructor laptop

```
ip route 0.0.0.0 0.0.0.0 10.12.1.10
```

### Block 4: the 12 PC ports

```
interface range fastEthernet 0/1 - 12
 switchport mode access
 spanning-tree portfast
 no shutdown
exit
```

### Block 5: console, remote login, save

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
| `ip route 0.0.0.0 0.0.0.0 10.12.1.10` | Anything not in the classroom (the internet) goes to the instructor laptop |
| `spanning-tree portfast` | A PC's port comes up at once instead of waiting about 30 seconds |
| `logging synchronous` | Switch messages don't cut through what you're typing |
| `line vty 0 4` | Lets you log in later over the network: `telnet 10.12.1.4` |

---

## 3. Check it on the switch

```
show ip interface brief
show running-config interface vlan 1
ping 10.12.1.10
```

| You want to see | If not |
|---|---|
| `Vlan1 … up  up` | `interface vlan 1` → `no shutdown`. At least one port with a cable must be connected |
| All 12 addresses (`10.1.1.4` to `10.12.1.4`) on Vlan1 | Re-paste Block 2 |
| `ping 10.12.1.10` → `!!!!!` | The laptop's cable is unplugged or not in ports 1 to 12, or the laptop isn't `10.12.1.10` |
| `% Invalid input` on `interface range fastEthernet 0/1 - 12` | Your ports have other names: run `show ip interface brief` and use the names it lists |

---

## 4. Check it from the instructor laptop

```powershell
ping 10.12.1.4        # the switch, from the laptop's own network
ping 10.1.1.4         # another PC's gateway: proves routing works
telnet 10.12.1.4      # optional: password C1sc0123
```

All must reply. Then from any student VM (after [conf.md](conf.md)):

```bash
ping -c 3 10.m.1.4        # its own gateway (the switch)
ping -c 3 10.12.1.10      # the instructor laptop
ping -c 3 10.1.1.50       # another PC's VM
```

---

## 5. Internet for the VMs (instructor laptop NAT)

The switch has no internet link of its own. It sends internet traffic to the laptop
(`10.12.1.10`), and the laptop must pass it out through Wi-Fi. On the laptop (Windows Server 2025),
as Administrator:

1. **Turn on NAT** in Routing and Remote Access: the Wi-Fi adapter (`WIFI`) is the public
   (internet) side, `TUNAY` is the private (classroom) side.
2. **Remove the default gateway from TUNAY**, but keep the `10.0.0.0/8` route to the switch.
   With both pointing at each other, a Wi-Fi outage would bounce internet traffic back and forth
   between the laptop and the switch.

Keep TUNAY's IP (`10.12.1.10`) and DNS (`127.0.0.1`) as they are. See
[classroom_network.md](classroom_network.md) for the laptop's network.

Check from a student VM:

```bash
ping -c 3 8.8.8.8         # internet through switch → laptop → Wi-Fi
ping -c 3 google.com      # DNS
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
| VMs reach each other but not the internet | Laptop NAT not set up, or laptop cable unplugged | Part 5; `ping 10.12.1.10` from the switch |
| A PC's port takes 30 seconds to work | PortFast missing | Re-paste Block 4 |
| Config is gone after a reboot | `write memory` wasn't run | Paste Part 2 again and finish with `write memory` |
| `Password:` at `enable` and you don't know it | The switch was set up before | Ask whoever set it up, or do a password recovery |
