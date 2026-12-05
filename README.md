# CloudPlus Documentation

Lab guides for the **Rivan Management Console** cloud course.

| Guide | For | What it covers |
|---|---|---|
| **[complete_setup.md](complete_setup.md)** | **Student PCs, start here** | **Everything in one guide, in order:** switch → push scripts → VMware → VM with Bridged + NAT adapters → Ubuntu → scripts → console → PC-to-PC check → VMware port forwarding for phones → Grafana DDoS demo. Changes only the switch and VMware |
| **[instructor_guide.md](instructor_guide.md)** | **Instructor laptop** | The laptop on Wi-Fi only: test that the Wi-Fi lets devices reach each other (`wifi-test.ps1`), configure the switch, push the scripts, find every student VM on the Wi-Fi (`find-lab-vms.ps1`), roster, and how to run the phone + flood + rate-limit demo |
| [conf.md](conf.md) | Instructor, in class | Build the lab server on each classroom PC: VMware VM → Ubuntu → internet check → SecureCRT → setup scripts → Docker → console at `http://10.m.1.50` |
| [day1_cloudinfra.md](day1_cloudinfra.md) | Students, Day 1 | Build the cloud topology step by step (VPC, subnets, IGW, route tables, security groups, EC2, RDS, S3, peering), with a check after every step. Ends with a final project: an HTML website designed with Gemini, deployed on EC2 with admin and user roles, backed up to S3 |
| [homesetup.md](homesetup.md) | Students, at home | The same setup on your own PC or laptop, with your home network's IP |
| [switch_setup.md](switch_setup.md) | Instructor, once | Configure the classroom Catalyst 3560 (`RIVAN-CORE`) as the gateway `10.m.1.4` for PCs 1 to 12, and routing between them (lab traffic only; each VM gets internet from its own NAT adapter). Copy-paste blocks for the console |
| [classroom_network.md](classroom_network.md) | Instructor, laptop **cabled** to the switch | Only if the laptop is on the classroom LAN: its network prep, `scan-network.ps1`, and phones through the laptop. With the laptop on Wi-Fi only, use [instructor_guide.md](instructor_guide.md) instead |
| [grafana_lab.md](grafana_lab.md) | Students, after setup | Run PostgreSQL, Grafana, a Flask API and an nginx phone page in Docker on the VM. The PC UI and the phone remote add (POST), list (GET), update (PUT) and delete (DELETE) items; the API logs every call, and the Grafana dashboard shows both stock and live traffic within 5 seconds. Ends with a DDoS demo: flood the lab with a load tester, then turn on an nginx rate limit and watch it absorb the burst. Includes building a panel by hand |
| [OVA_SHARING.md](OVA_SHARING.md) | Instructor | Export the finished VM as an OVA and share it |

**Order:** `conf.md` (or `homesetup.md` at home) → `day1_cloudinfra.md`. `grafana_lab.md` works any time after setup.

**Network:** each VM has two adapters. **Bridged** = the classroom LAN at `10.m.1.50` through the switch ([switch_setup.md](switch_setup.md)); **NAT** = internet through the PC's own Wi-Fi. The switch never carries internet traffic.

**Setup order:** [instructor_guide.md](instructor_guide.md) "Before class" (Wi-Fi test, switch, push scripts) → [complete_setup.md](complete_setup.md) on every student PC → [instructor_guide.md](instructor_guide.md) "During setup" and "Running the demo".

`m` in the guides is the PC's monitor number: PC 1 is `10.1.1.50`, PC 17 is `10.17.1.50`.

Screenshots are in [`img/setup`](img/setup) (lab server setup) and [`img/day1`](img/day1) (Day 1 topology).

The console's source code and setup scripts are in [Gabi-comm/Rivan-Management-Console](https://github.com/Gabi-comm/Rivan-Management-Console).
