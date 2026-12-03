# CloudPlus Documentation

Lab guides for the **Rivan Management Console** cloud course.

| Guide | For | What it covers |
|---|---|---|
| [conf.md](conf.md) | Instructor, in class | Build the lab server on each classroom PC: VMware VM → Ubuntu → internet check → SecureCRT → setup scripts → Docker → console at `http://10.m.1.50` |
| [day1_cloudinfra.md](day1_cloudinfra.md) | Students, Day 1 | Build the cloud topology step by step (VPC, subnets, IGW, route tables, security groups, EC2, RDS, S3, peering), with a check after every step. Ends with a final project: an HTML website designed with Gemini, deployed on EC2 with admin and user roles, backed up to S3 |
| [homesetup.md](homesetup.md) | Students, at home | The same setup on your own PC or laptop, with your home network's IP |
| [OVA_SHARING.md](OVA_SHARING.md) | Instructor | Export the finished VM as an OVA and share it |

**Order:** `conf.md` (or `homesetup.md` at home) → `day1_cloudinfra.md`.

`m` in the guides is the PC's monitor number: PC 1 is `10.1.1.50`, PC 17 is `10.17.1.50`.

Screenshots are in [`img/setup`](img/setup) (lab server setup) and [`img/day1`](img/day1) (Day 1 topology).

The console's source code and setup scripts are in [Gabi-comm/Rivan-Management-Console](https://github.com/Gabi-comm/Rivan-Management-Console).
