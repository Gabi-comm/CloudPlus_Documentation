# Day 1 · Build the cloud topology (step by step, with checks)

Do this **after** [conf.md](conf.md): your VM is at `10.m.1.50` and the Rivan Console opens in the browser.
Every step ends with a **✅ Check**. Don't go to the next step until the check passes.

> `m` = your monitor number. The screenshots were taken on PC 1, so they show `student1-…`.
> Use **your** number: `student<m>-vpc`, `student<m>-key`, and so on.

---

## The topology you are building

```
                       Tunay na LAN 10.m.1.0/24
  Your PC ── SecureCRT ──► Rivan VM 10.m.1.50 (the "cloud")
                                   │
     ┌─────────────────────────────┴────────────────────────────────┐
     │ VPC student<m>-vpc 10.100.0.0/16   (region ap-southeast-1)   │
     │                                                              │
     │  public-a  10.100.1.0/24 (1a) ── public-rt: 0.0.0.0/0 → IGW  │
     │     └─ web-1  (Ubuntu, web-sg, public IP)                    │
     │                                                              │
     │  private-a 10.100.2.0/24 (1a) ┐  main route table: local only│
     │  private-b 10.100.3.0/24 (1b) ┘                              │
     │     └─ student<m>-db (MySQL, db-sg)                          │
     │                                                              │
     │  web-sg: SSH 22 + HTTP 80 from anywhere, ICMP from the VPC   │
     │  db-sg : MySQL 3306 only from web-sg                         │
     └──────────────────────────────────────────────────────────────┘
```

**Why 10.100.0.0/16 and not 10.m.0.0/16?** The classroom LAN is `10.m.1.0/24`. A VPC of `10.m.0.0/16`
would contain the LAN's own addresses, so routes get confusing. Always pick a VPC range that does
**not** overlap any network you need to reach. This is the same rule you'll follow in real AWS with VPNs.

| Item | Value |
|---|---|
| VPC | `student<m>-vpc` · `10.100.0.0/16` |
| Subnets | `public-a` 10.100.1.0/24 (1a) · `private-a` 10.100.2.0/24 (1a) · `private-b` 10.100.3.0/24 (1b) |
| Internet gateway | `student<m>-igw` |
| Route table | `public-rt`: `0.0.0.0/0 → student<m>-igw`, associated with `public-a` |
| Security groups | `web-sg`, `db-sg` |
| Key pair | `student<m>-key` (.pem) |
| EC2 | `web-1`: Ubuntu 24.04, t3.micro, public-a |
| RDS | `student<m>-db`: MySQL, subnet group `student<m>-db-subnets` |

---

## Step 1 · Sign in and choose the region

1. Open `http://10.m.1.50` and sign in with the account you created in conf.md.
2. Top right, check that the region says **Manila (Local Zone)** / ap-southeast-1.

![Console home](img/day1/01-console-home.png)

✅ **Check:** the Console Home loads and shows your account name top right.

---

## Step 2 · Look at the default VPC first

Every new account already has a **default VPC** (`172.31.0.0/16`) with one public subnet per AZ.
Search **VPC** → **Your VPCs**.

![Default VPC](img/day1/02-default-vpc.png)

✅ **Check:** you see one VPC with CIDR `172.31.0.0/16` and **Default VPC: Yes**.

> **Ask the class:** if a default VPC already works, why build our own? *(You choose the IP plan,
> which subnets are private, and who can talk to whom.)*

---

## Step 3 · Create your VPC

**VPC → Your VPCs → Create VPC**
- Resources to create: **VPC only**
- Name tag: `student<m>-vpc`
- IPv4 CIDR: `10.100.0.0/16`
- Leave IPv6 off, Tenancy default → **Create VPC**

![Create VPC form](img/day1/03-create-vpc.png)

![VPC created](img/day1/04-vpc-created.png)

✅ **Check:** the result page shows your VPC ID (`vpc-…`) and state **Available**.

---

## Step 4 · Create three subnets

**Subnets → Create subnet** → VPC ID: `student<m>-vpc`. Press **Add new subnet** twice so you have three:

| # | Name | Availability Zone | IPv4 subnet CIDR |
|---|---|---|---|
| 1 | `public-a` | ap-southeast-1a | `10.100.1.0/24` |
| 2 | `private-a` | ap-southeast-1a | `10.100.2.0/24` |
| 3 | `private-b` | ap-southeast-1b | `10.100.3.0/24` |

![Create subnets](img/day1/05-create-subnets.png)

→ **Create subnet**

![Subnets list](img/day1/06-subnets-list.png)

✅ **Check:**
- All three show **Available** in `student<m>-vpc`.
- Each one shows **251** available IPs (AWS keeps 5 of the 256).
- **Overlap test:** try to create `test` = `10.100.1.128/25`. The console **refuses** it because it overlaps `public-a`. Cancel.

---

## Step 5 · Internet gateway

**Internet gateways → Create internet gateway** → name `student<m>-igw` → **Create**.

![Create IGW](img/day1/07-create-igw.png)

Select it → **Actions → Attach to VPC** → `student<m>-vpc` → **Save changes**.

![Attach IGW](img/day1/08-attach-igw.png)

✅ **Check:** after a refresh (🔄 button), the state is **Attached** and the VPC column shows `student<m>-vpc`.

---

## Step 6 · Public route table

1. **Route tables → Create route table** → name `public-rt`, VPC `student<m>-vpc` → **Create**.
2. **Routes** tab → **Edit routes** → **Add route**:
   - Destination `0.0.0.0/0` → Target **Internet Gateway: student<m>-igw** → **Save changes**.

   ![Edit routes](img/day1/09-edit-routes.png)

3. **Subnet associations** tab → **Edit subnet associations** → tick **public-a** only → **Save**.

   ![Subnet association](img/day1/10-subnet-association.png)

![Routes check](img/day1/11-routes-check.png)

✅ **Check:**
- `public-rt` has two routes, both **Active**: `10.100.0.0/16 → local` and `0.0.0.0/0 → igw-…`.
- `public-a` is associated with `public-rt`; `private-a` and `private-b` are still on the **Main** table (local only).

> **Ask:** what makes a subnet "public"? Not its name: **the route to an internet gateway**.
> *(Try it: adding the 0.0.0.0/0 route **before** attaching the IGW is refused, like AWS.)*

*Optional (costs money):* NAT gateway in `public-a` + a private route table `0.0.0.0/0 → NAT`.
Show the hourly cost on the Console Home cost card, then delete it.

---

## Step 7 · Security groups

**VPC → Security groups → Create security group**

**web-sg** (VPC `student<m>-vpc`), inbound:

| Type | Port | Source |
|---|---|---|
| SSH | 22 | `0.0.0.0/0` |
| HTTP | 80 | `0.0.0.0/0` |
| All ICMP | – | `10.100.0.0/16` (ping inside the VPC) |

![web-sg](img/day1/12-web-sg.png)

**db-sg** (VPC `student<m>-vpc`), inbound:

| Type | Port | Source |
|---|---|---|
| MySQL/Aurora | 3306 | **the `sg-…` ID of web-sg** (type `sg-` and pick it, not an IP) |

![db-sg](img/day1/13-db-sg.png)

✅ **Check:** the Security groups list shows `web-sg` with **3 permission entries** and `db-sg` with **1**, both in `student<m>-vpc`.

> **Talk point:** the db-sg rule means "anything wearing the web-sg badge." It keeps working when
> web servers are added or their IPs change.

---

## Step 8 · Key pair and the web server (EC2)

**EC2 → Instances → Launch instances**
1. Name `web-1`, AMI **Ubuntu Server 24.04 LTS**, type **t3.micro**.
2. Key pair → **Create new key pair** → `student<m>-key`, RSA, `.pem` → **Create key pair**.
   The browser downloads `student<m>-key.pem`. **Keep it.** It is the only copy.

   ![Key pair](img/day1/14-key-pair.png)

3. **Network settings:** VPC `student<m>-vpc`, subnet **public-a**, **Auto-assign public IP: Enable**,
   **Select existing security group → web-sg**. Storage 8 GiB gp3 → **Launch instance**.

   ![Launch network settings](img/day1/15-launch-network.png)

![Instance running](img/day1/16-instance-running.png)

✅ **Check:**
- The instance goes **Pending → Running** with private IP `10.100.1.x` and the key/SG you chose.
- **Log in with SecureCRT:** select `web-1` → **Connect** → **SSH client** tab. It shows a command like
  `ssh -i "student<m>-key.pem" ubuntu@10.m.1.50 -p 22xxx`.
  In SecureCRT: **Quick Connect** → Hostname `10.m.1.50`, Port `22xxx`, Username `ubuntu`,
  Authentication **PublicKey** → *Properties* → *Use identity or certificate file* → choose the `.pem`.
- Inside web-1:
  ```bash
  hostname -I                 # 10.100.1.x
  ip route                    # default via 10.100.1.1
  ```
- **SG test:** remove the SSH rule from web-sg and reconnect. It is **refused**. Put the rule back.

*Optional private server:* launch `app-1` in **private-a**, **Auto-assign public IP: Disable**, web-sg.
From web-1: `ping 10.100.2.x` works (ICMP from the VPC). From your PC there is no way in: it has no public port.

---

## Step 9 · The database (RDS) in the private subnets

1. **RDS → Subnet groups → Create DB subnet group** → name `student<m>-db-subnets`,
   VPC `student<m>-vpc`, tick **private-a** and **private-b** → **Create**.

   ![DB subnet group](img/day1/17-db-subnet-group.png)

2. **RDS → Databases → Create database**: Standard create, **MySQL**, template **Free tier**,
   identifier `student<m>-db`, master user `admin`, **Auto generate password** (copy it when it's shown, only once),
   class `db.t3.micro`, initial database name `labdb`.

   ![RDS settings](img/day1/18-rds-settings.png)

3. **Connectivity:** subnet group `student<m>-db-subnets`, **Public access: No**, VPC security group **db-sg** only
   (untick default) → **Create database**.

   ![RDS connectivity](img/day1/19-rds-connectivity.png)

✅ **Check:**
- Status goes **Creating → Available** (the first DB in a VM takes 1–2 minutes: it pulls/starts a real MySQL container).
- **Connectivity & security** shows a private IP in `10.100.2.x` or `10.100.3.x` and an **Endpoint inside the VPC**.
- From **web-1** (SecureCRT):
  ```bash
  sudo apt-get install -y mysql-client
  mysql -h <endpoint inside the VPC> -u admin -p -e "SELECT VERSION();"
  ```
  It answers, because db-sg allows 3306 from web-sg.
- **Negative test:** from `app-1` (or after removing the 3306 rule) the same command **hangs and times out**. The database's SG drops it.

Make a small table to use later:
```sql
CREATE TABLE labdb.items (id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(50), price DECIMAL(8,2));
INSERT INTO labdb.items (name, price) VALUES ('Router', 3500), ('Switch', 2200), ('Cable', 150);
SELECT * FROM labdb.items;
```

---

## Step 10 · S3 and access keys (RivanShell)

1. Account menu (top right) → **Security credentials → Create access key**. Copy the secret now; it is shown once.
2. **S3 → Create bucket** `rivan-<yourname>-<m>`.
3. Open **RivanShell** (terminal icon in the header):
   ```bash
   aws configure                      # access key, secret, region ap-southeast-1, output json
   aws s3 ls
   echo "Hello from PC <m>" > hello.txt
   aws s3 cp hello.txt s3://rivan-<yourname>-<m>/
   aws s3 ls s3://rivan-<yourname>-<m>/
   ```

✅ **Check:** `aws s3 ls s3://rivan-<yourname>-<m>/` lists `hello.txt`, and the object also shows in the S3 console.

*Optional:* **VPC → Endpoints → Create endpoint** → service S3 (Gateway) → `student<m>-vpc` → route tables.
A `pl-…` route appears in the selected route tables.

---

## Step 11 (optional) · VPC peering

1. Create a second VPC `peer-vpc` = `10.200.0.0/16` with one subnet `peer-a` = `10.200.1.0/24`
   and launch `peer-1` (Ubuntu, a SG allowing All ICMP from `10.100.0.0/16`).
2. **Peering connections → Create peering connection**: requester `student<m>-vpc`, accepter `peer-vpc` →
   select it → **Actions → Accept request** (type `accept` to confirm). State becomes **Active**.
3. Add routes on **both** sides:
   - `public-rt`: `10.200.0.0/16 → pcx-…`
   - `peer-vpc` main route table: `10.100.0.0/16 → pcx-…`

✅ **Check:** from web-1, `ping 10.200.1.x` answers. Delete one of the two routes and it stops: **both directions need a route.**
Try to peer two VPCs with the **same** CIDR: the console refuses (overlapping CIDRs can't be peered).

---

## Final checklist (show the instructor)

- [ ] `student<m>-vpc` 10.100.0.0/16 with 3 subnets in 2 AZs
- [ ] IGW attached, `public-rt` with `0.0.0.0/0 → IGW`, only `public-a` associated
- [ ] `web-sg` (22/80/ICMP) and `db-sg` (3306 from web-sg)
- [ ] `web-1` running in public-a, SecureCRT login with the `.pem`
- [ ] `student<m>-db` **Available**, `mysql` works from web-1 and fails from anywhere else
- [ ] `hello.txt` in your bucket from RivanShell

## Cleanup (in this order)

Dependencies block deletes, just like AWS. Delete in this order:
1. RDS database (untick *final snapshot*) → DB subnet group
2. EC2 instances (Terminate) → key pair (optional)
3. Peering connection, NAT gateway, Elastic IPs (if you made them)
4. Security groups `db-sg` then `web-sg`
5. Route table `public-rt` (disassociate first) → detach and delete the IGW
6. Subnets → the VPC

✅ **Check:** **Your VPCs** shows only the default VPC again, and the cost card stops growing.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| "CIDR overlaps" when creating a subnet | Pick a range inside 10.100.0.0/16 that no other subnet uses. |
| Can't add `0.0.0.0/0 → IGW` | Attach the IGW to the VPC first. |
| IGW still shows *Detached* after attach | Press the refresh (🔄) button on the list. |
| SecureCRT: connection refused | web-sg has no SSH rule, or the instance isn't Running yet, or wrong port. Use the port on the Connect page. |
| SecureCRT: "no supported authentication methods" | Username must be `ubuntu`; choose the `.pem` under PublicKey → Properties. |
| `mysql` hangs from web-1 | db-sg source must be **web-sg**, and web-1 must use web-sg. |
| RDS stuck in *Creating* | First DB pulls the MySQL image. Check `docker ps` on the VM (conf.md §9). |
| Connect page says "simulated" | The VM's EC2 agent isn't running. On the VM: `cd ~/Rivan-Management-Console && docker compose ps`. |
