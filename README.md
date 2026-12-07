# CloudPlus Documentation

Lab guides for the **Rivan Management Console** cloud course.

| Guide | For | What it covers |
|---|---|---|
| **[golden_vm.md](golden_vm.md)** | **Instructor: build once, copy everywhere** | Rebuild the Rivan Console VM exactly as configured (Bridged `10.m.1.50` + NAT internet), zip it, and set up every PC from the zip: VMware settings, per-PC number, checks, student notes, daily use, troubleshooting |
| [conf.md](conf.md) | Instructor, in class | Build the lab server on each classroom PC: VMware VM → Ubuntu → internet check → SecureCRT → setup scripts → Docker → console at `http://10.m.1.50`. **Part 11:** VMs with a second (NAT) adapter, copied VMs, what to brief students, and a smoke test before Day 1 |
| [day1_cloudinfra.md](day1_cloudinfra.md) | Students, Day 1 | Build the cloud topology step by step (VPC, subnets, IGW, route tables, security groups, EC2, RDS, S3, peering), with a check after every step. S3 includes hosting the **For Sale!** static website from a public bucket ([`s3_website/`](s3_website)). Ends with a final project: the same For Sale! shop copied from S3 to EC2 and served by nginx with admin and user roles, then backed up to the private bucket |
| [s3_website/](s3_website) | Students, Day 1 Steps 10.2 and 12 | The **For Sale!** static site (HTML, CSS, `js/auth.js`, `UI-cloud/` pictures) to upload to an S3 bucket with website hosting |
| [homesetup.md](homesetup.md) | Students, at home | The same setup on your own PC or laptop, with your home network's IP |
| [ddos_lab.md](ddos_lab.md) | Students, separate lab | **Not part of the Rivan Console setup.** Each student has a second VM (`DDoS-Lab-m`, `10.m.1.150`) and their own **Cisco Aironet 2700** Access Point (a bridge managed at `10.m.10.3`, Wi-Fi `Grafana-m`), set up from the PC with `autowifi.py`. The **mobile app comes prebuilt** (PostgreSQL, a Flask API, an nginx phone remote and a ping logger): copy, start, test with phones. Students then build **Grafana from scratch**: add it to the stack, connect the database, build the dashboard panel by panel. Finally an HTTP flood and a ping flood, and the defences: an nginx rate limit and a firewall ping limit |
| [ddos_lab_files/](ddos_lab_files) | Instructor | `inventory-lab.tar.gz` (the prebuilt mobile app, no Grafana) and `autowifi.py` + `autoAP-temp.json` (sets up the Aironet AP's Wi-Fi over telnet with netmiko; set `"monitor"` to the PC number) |
| [OVA_SHARING.md](OVA_SHARING.md) | Instructor | Export the finished VM as an OVA and share it |

**Order:** `conf.md` (or `homesetup.md` at home) → `day1_cloudinfra.md`. `ddos_lab.md` is a separate lab on its own machine.

No classroom router on the LAN? [conf.md 3.1](conf.md#31-no-classroom-router-internet-through-vmware-nat) gives the VM internet through VMware NAT while it keeps `10.m.1.50`.

`m` in the guides is the PC's monitor number: PC 1 is `10.1.1.50`, PC 17 is `10.17.1.50`.

Screenshots are in [`img/setup`](img/setup) (lab server setup) and [`img/day1`](img/day1) (Day 1 topology).

The console's source code and setup scripts are in [Gabi-comm/Rivan-Management-Console](https://github.com/Gabi-comm/Rivan-Management-Console).
