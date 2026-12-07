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

  S3 (regional, outside the VPC)
     rivan-<yourname>-<m>     private: access keys + website backup (Steps 10, 12.7)
     forsale-<yourname>-<m>   public:  static website "For Sale!" (10.2), copied to web-1 (12.2)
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
| S3 | `rivan-<yourname>-<m>` (private, website backup) · `forsale-<yourname>-<m>` (public static website) |
| Website (final project) | **For Sale!** on `web-1` (nginx), copied from `forsale-…`: pages public, `user.html` users + admins, `admin.html` admins only |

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
   **Select existing security group → web-sg**. Storage 8 GiB gp3.

   ![Launch network settings](img/day1/15-launch-network.png)

4. **Advanced details → User data**, paste this (it lets the classroom's SecureCRT 8.1 log in with the RSA key):

   ```bash
   #!/bin/bash
   echo 'PubkeyAcceptedAlgorithms +ssh-rsa' > /etc/ssh/sshd_config.d/10-securecrt.conf
   service ssh reload
   ```

   > **Why?** Ubuntu 24.04 refuses RSA logins signed with SHA-1 (`ssh-rsa`), which is what SecureCRT 8.1 sends.
   > Without this line you get *"Public-key authentication with the server for user ubuntu failed"* even with the right `.pem`.
   > User data runs **once, as root, at first boot**. Real AWS works the same way, and this is how admins fix a server before anyone can log in.

   📝 **Save these three lines in Notepad** on your PC. You'll paste them into User data for every Ubuntu instance you launch.

   Then **Launch instance**.

![Instance running](img/day1/16-instance-running.png)

✅ **Check:**
- The instance goes **Pending → Running** with private IP `10.100.1.x` and the key/SG you chose.
- **Log in with SecureCRT:** select `web-1` → **Connect** → **SSH client** tab. It shows a command like
  `ssh -i "student<m>-key.pem" ubuntu@10.m.1.50 -p 22xxx`.
  In SecureCRT: **Quick Connect** → Hostname `10.m.1.50`, Port `22xxx`, Username `ubuntu`,
  Authentication: tick only **PublicKey** → *Properties* → *Use session public key setting* → *Use identity or certificate file* → **…**
  The file dialog only shows `*.pub` files and the `.pem` is hidden: type the full path in **File name**
  (for example `C:\Users\<you>\Downloads\student<m>-key.pem`) → **Open** → **OK** → **Connect** → **Accept & Save**.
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

## Step 10 · S3: access keys, a private bucket, and a static website

### 10.1 Access keys and a private bucket (RivanShell)

1. Account menu (top right) → **Security credentials → Create access key**. Copy the secret now; it is shown once.
2. **S3 → Create bucket** `rivan-<yourname>-<m>`.
3. Open **RivanShell** (terminal icon in the header):
   ```bash
   aws configure                      # access key, secret, region ap-southeast-1, output json
   aws s3 ls
   ```

✅ **Check:** `aws s3 ls` lists your bucket `rivan-<yourname>-<m>`. Keep the access key: Step 12 backs your website up to this bucket.

*Optional:* **VPC → Endpoints → Create endpoint** → service S3 (Gateway) → `student<m>-vpc` → route tables.
A `pl-…` route appears in the selected route tables.

### 10.2 Host a static website from a bucket ("For Sale!")

A bucket can serve a whole website by itself: no server, no nginx. You'll host a ready-made shop,
**For Sale!**, from a **second, public** bucket.

```
 Browser ──► http://10.m.1.50/s3-website/forsale-<yourname>-<m>/ ──► S3 bucket forsale-<yourname>-<m>
                                                                    index.html, signin.html, …, css/, js/, UI-cloud/
```

> **Why a second bucket?** This one becomes **public** (anyone can read every object). Your backup
> bucket `rivan-<yourname>-<m>` must stay **private**: in Step 12.7 it holds your site's pages,
> including the ones nginx protects with a password.

**1. Get the files.** The site is in this repo's [`s3_website/`](s3_website) folder (the instructor
shares it). Copy the whole folder to your PC, e.g. `Desktop\s3_website`. It holds:

```
index.html  signin.html  signup.html  user.html  admin.html  error.html  rivan-logo.png
css/style.css
js/auth.js
UI-cloud/   c1.jpg c2.jpg c3.jpeg p1.jpg … p5.jpg w1.jpg w2.png w3.jpg
```

**2. Create the bucket.** **S3 → Create bucket** `forsale-<yourname>-<m>` (lowercase). Under
**Block Public Access settings for this bucket**, **untick** *Block all public access* and tick the
acknowledgement → **Create bucket**.

**3. Upload the site.** Open the bucket → **Upload**:
- **Add files** → select the 7 files: `index.html`, `signin.html`, `signup.html`, `user.html`,
  `admin.html`, `error.html`, `rivan-logo.png`.
- **Add folder** → `css`. Again **Add folder** → `js`. Again → `UI-cloud`.
- **Upload**.

✅ **Check:** **Objects** shows the 7 files and 3 folders `css/`, `js/`, `UI-cloud/`. Open `css/`:
it holds `style.css`. (Folders must be added with **Add folder**, or the files land at the top and
the pages lose their styles and pictures.)

**4. Turn on website hosting.** **Properties → Static website hosting → Edit** → **Enable**,
*Host a static website*, Index document `index.html`, Error document `error.html` → **Save changes**.
The section now shows the **Bucket website endpoint**: `http://10.m.1.50/s3-website/forsale-<yourname>-<m>/`.

Open it now: **403 Access Denied**. Website hosting alone doesn't make the objects public.

**5. Make the objects public: bucket policy.** **Permissions → Bucket policy → Edit**, paste (put
**your** bucket name in `Resource`) → **Save changes**:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadForWebsite",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::forsale-<yourname>-<m>/*"
    }
  ]
}
```

| Part | Means |
|---|---|
| `"Principal": "*"` | anyone, no account or key needed |
| `"Action": "s3:GetObject"` | may **read** objects (not list, upload or delete) |
| `"Resource": "…/*"` | every object in this bucket, and only this bucket |

**6. Open the site:** `http://10.m.1.50/s3-website/forsale-<yourname>-<m>/`. **Keep the `/` at the
end**: without it the pages look for their files one folder up and load without styles or pictures.

✅ **Check:**
- The home page opens with the logo and the **For Sale!** title.
- **Sign in** as `user@rivan.test` / `pass` → **The Shop** (three collections you can slide).
- **Sign out**, sign in as `admin@rivan.test` / `pass` → **Role Manager**.
- Open `…/forsale-<yourname>-<m>/nothing.html` → the **Sold out! 404** page (your error document).
- A classmate opens your URL from their PC: it works for them too.

> **Talk point: this login is not security.** After signing in, the address ends with
> `#as=…`: the console serves bucket websites in a **sandbox** (no cookies, no browser storage), so
> the demo keeps who you are in the address. Change it and you're someone else: open
> `…/forsale-<yourname>-<m>/admin.html#as=%7B%22role%22%3A%22admin%22%7D` and the admin page opens
> with no password. The accounts are also readable in `js/auth.js`. A static site can only
> *pretend* to log in; Step 12 does it properly, on a server (nginx checks the password).
>
> In real AWS the same bucket would be served at
> `http://forsale-<yourname>-<m>.s3-website-ap-southeast-1.amazonaws.com`.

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

## Step 12 · Final project: deploy the shop with roles (admin and user)

You now have a real network, a real server and real buckets. Put the **For Sale!** shop from
Step 10.2 on **web-1**, the way a small company would: copy it from S3, serve it with nginx, and let
**the server** decide who may open which page.

```
 Copy in:  s3://forsale-<yourname>-<m>/ ──► aws s3 sync ──► web-1:/var/www/site

 Browser ──► http://10.m.1.50:22xxx ──► web-1 (nginx)  /var/www/site
                                          ├── index.html, signin.html, signup.html, …   everyone
                                          ├── user.html     users + admins   (nginx login)
                                          └── admin.html    admins only      (nginx login)

 Backup:   web-1 ──► aws s3 sync ──► s3://rivan-<yourname>-<m>/site/   (private)
```

**Who can open what**

| Account | Role | `/` and the other pages | `/user.html` (Shop) | `/admin.html` (Role Manager) |
|---|---|---|---|---|
| *(nobody logged in)* | visitor | ✅ | ❌ 401 | ❌ 401 |
| `juan` | user | ✅ | ✅ | ❌ 401 |
| `boss` | admin | ✅ | ✅ | ✅ |

> **Key idea: two locks.** The shop has its own **Sign in** page, but that check runs in the
> **browser** (`js/auth.js`), and anyone can read its passwords. nginx's login is checked by the
> **server**: no password, no page. You'll prove the difference in 12.6.

### 12.1 Install the web server on web-1

In SecureCRT, logged in to **web-1** (Step 8):

Paste and run **one line at a time** (when several lines are pasted at once, `apt-get` swallows the lines after it):

```bash
sudo apt-get update && sudo apt-get install -y nginx apache2-utils
```
*(nginx = web server, apache2-utils = the `htpasswd` tool. "nginx is not running" at the end is normal; you start it in 12.4.)*

```bash
sudo mkdir -p /var/www/site && sudo chown -R ubuntu:ubuntu /var/www/site
```

✅ **Check:** `nginx -v` prints a version, and `ls -ld /var/www/site` shows the folder owned by `ubuntu`. (If `apt-get` can't reach the internet, check Step 6: web-1 must be in `public-a`, and `public-rt` must have `0.0.0.0/0 → IGW`.)

### 12.2 Copy the shop from S3 to web-1

The AWS CLI is already installed on every instance. Give it your access key:

```bash
aws configure
```
Type the 4 answers: your **Access key ID** and **Secret access key** from Step 10.1, region **`ap-southeast-1`**, output **`json`**.
Use the access key of the **same console account** that owns web-1 and the buckets.

Then copy the whole site from your website bucket (one line at a time):

```bash
aws s3 sync s3://forsale-<yourname>-<m>/ /var/www/site/
```
```bash
find /var/www/site -type f | sort
```

✅ **Check:** 20 files: `admin.html`, `error.html`, `index.html`, `rivan-logo.png`, `signin.html`,
`signup.html`, `user.html`, `css/style.css`, `js/auth.js` and 11 pictures in `UI-cloud/`.
`find /var/www/site -type f | wc -l` prints `20`.

> **Talk point:** the bucket is the source of truth and the server pulls from it. Change a page,
> upload it to the bucket, run the same `sync` on every web server: that's a deployment.

### 12.3 Create the accounts (roles)

Two password files, one per role. A user's name goes in the **users** file; an admin goes in **both**.

```bash
sudo htpasswd -c /etc/nginx/users.htpasswd juan     # user  (type a password twice)
sudo htpasswd    /etc/nginx/users.htpasswd boss     # admin also counts as a user
sudo htpasswd -c /etc/nginx/admins.htpasswd boss    # admin (use the same password as above)
sudo cat /etc/nginx/users.htpasswd                  # names + hashed passwords, never plain text
```

> `-c` **creates** a new file. Use it only for the first account in each file, or you erase the others.

### 12.4 Configure nginx and start it

```bash
sudo tee /etc/nginx/sites-available/site >/dev/null <<'NGINX'
server {
    listen 80 default_server;
    root /var/www/site;
    index index.html;
    absolute_redirect off;            # keep redirects on the 22xxx port you browse with
    error_page 404 /error.html;       # the shop's "Sold out!" page

    location / {                      # public: home, sign in, sign up, css, js, pictures
        try_files $uri $uri/ =404;
    }
    location = /user.html {           # role: user (users + admins)
        auth_basic "Staff area";
        auth_basic_user_file /etc/nginx/users.htpasswd;
    }
    location = /admin.html {          # role: admin only
        auth_basic "Admin panel";
        auth_basic_user_file /etc/nginx/admins.htpasswd;
    }
}
NGINX
```

✅ `cat /etc/nginx/sites-available/site` shows the whole block, ending with `}`.

**Turn it on.** Run these **one line at a time** (SecureCRT can drop the end of a long paste):

```bash
sudo rm -f /etc/nginx/sites-enabled/default
```
```bash
sudo ln -sf /etc/nginx/sites-available/site /etc/nginx/sites-enabled/site
```
```bash
sudo nginx -t
```
*(must say "syntax is ok" and "test is successful")*
```bash
sudo service nginx restart
```
```bash
sudo mkdir -p /etc/rivan && echo nginx | sudo tee -a /etc/rivan/autostart
```
*(starts nginx again after every stop/start of web-1; Rivan instances have no systemd)*

✅ **Check (on web-1):**
```bash
curl -s -o /dev/null -w "%{http_code}\n" http://localhost/                               # 200
curl -s -o /dev/null -w "%{http_code}\n" http://localhost/css/style.css                  # 200
curl -s -o /dev/null -w "%{http_code}\n" http://localhost/user.html                      # 401 (no login)
curl -s -o /dev/null -w "%{http_code}\n" -u juan:<password> http://localhost/user.html   # 200
curl -s -o /dev/null -w "%{http_code}\n" -u juan:<password> http://localhost/admin.html  # 401 (juan is not admin)
curl -s -o /dev/null -w "%{http_code}\n" -u boss:<password> http://localhost/admin.html  # 200
curl -s -o /dev/null -w "%{http_code}\n" http://localhost/nothing.html                   # 404 (the Sold out! page)
```

### 12.5 Open it in the browser

1. Console → **EC2 → Instances → web-1 → Connect**. Under **Published ports** find `80 → 22xxx`.

   ![Connect dialog with published ports](img/day1/20-connect-ports.png)

2. On your PC open **`http://10.m.1.50:22xxx`** (your number and port), in an **Incognito window** (Ctrl+Shift+N).

✅ **Check, in a new Incognito window each time** (the browser remembers an nginx login until the window is closed):

- The **For Sale!** home page opens with no login, with its logo and styles.
- **Sign in** with the shop's demo account `user@rivan.test` / `pass`. The shop sends you to
  `user.html`, and now **the browser asks for a login**: that's nginx. Click **Cancel**: *401
  Authorization Required*. Reload and log in as `juan`: **The Shop** opens.
- New Incognito window → `http://10.m.1.50:22xxx/admin.html`. nginx asks first: `juan` is
  refused (the box comes back). Close the window, open a new one, log in as `boss`. The page then
  sends you to its own Sign in: use `admin@rivan.test` / `pass` → **Role Manager**.
- `http://10.m.1.50:22xxx/nothing.html` → the shop's **Sold out!** 404 page.
- A classmate opens your URL from their PC: they see the home page but can't get into `admin.html`.

**See who did what:** `sudo tail /var/log/nginx/access.log`. The third column is the **user name** (`-` = nobody logged in),
then the status code: `200` = allowed, `401` = login needed or refused.

### 12.6 Break it on purpose (5 min)

1. **Read the shop's passwords.** Open `http://10.m.1.50:22xxx/js/auth.js`: the demo accounts and
   their passwords are right there, in plain text. That lock (the page's) protects nothing. Now
   sign in with them and go to `user.html`: nginx still asks for `juan`. The server's lock holds.
2. **No server, no lock.** Open the S3 copy from Step 10.2 and the `#as=` trick: there is no
   server in front of a bucket website, so `admin.html` opens for anyone. A page that needs a real
   login can't be a static website.
3. **The first gate.** Remove the **HTTP 80** rule from `web-sg` → the site stops loading. Put it
   back → it loads again. The security group is the first gate; nginx roles are the second.

### 12.7 Back up the website to S3

The access key is already set (12.2). One line at a time:
```bash
aws s3 sync /var/www/site s3://rivan-<yourname>-<m>/site/
```
```bash
aws s3 ls s3://rivan-<yourname>-<m>/site/ --recursive
```

✅ **Check:** the same 20 files are listed under `site/` (`site/index.html`, `site/css/style.css`,
`site/UI-cloud/c1.jpg`, …), and the S3 console shows the `site/` folder in your **private** bucket.

**Restore test:**
```bash
rm /var/www/site/index.html
```
Reload the home page in the browser: **403 Forbidden** (nginx won't list a folder that has no `index.html`). Now restore it:
```bash
aws s3 cp s3://rivan-<yourname>-<m>/site/index.html /var/www/site/index.html
```
Reload: the site is back.

> **Talk point:** the site is backed up, but the **password files are not** (they live in
> `/etc/nginx`). Ask: *should passwords go in a bucket? Who could read them?* And why does the
> backup go to the **private** bucket, not the public `forsale-` one?

---

## Final checklist (show the instructor)

- [ ] `student<m>-vpc` 10.100.0.0/16 with 3 subnets in 2 AZs
- [ ] IGW attached, `public-rt` with `0.0.0.0/0 → IGW`, only `public-a` associated
- [ ] `web-sg` (22/80/ICMP) and `db-sg` (3306 from web-sg)
- [ ] `web-1` running in public-a, SecureCRT login with the `.pem`
- [ ] `student<m>-db` **Available**, `mysql` works from web-1 and fails from anywhere else
- [ ] **Website** at `http://10.m.1.50:<port>`: home page public, `user.html` opens for `juan`, `admin.html` only for `boss`
- [ ] The site backed up in `s3://rivan-<yourname>-<m>/site/` (bucket stays private)
- [ ] **For Sale!** at `http://10.m.1.50/s3-website/forsale-<yourname>-<m>/`: home page public, sign-in works, 404 page shows

## Cleanup (in this order)

Dependencies block deletes, just like AWS. Delete in this order:
1. RDS database (untick *final snapshot*) → DB subnet group
2. EC2 instances (Terminate) → key pair (optional)
3. Peering connection, NAT gateway, Elastic IPs (if you made them)
4. Security groups `db-sg` then `web-sg`
5. Route table `public-rt` (disassociate first) → detach and delete the IGW
6. Subnets → the VPC
7. S3: **empty** then delete `forsale-<yourname>-<m>` (a public bucket shouldn't be left behind)
8. *(Optional)* S3: empty and delete `rivan-<yourname>-<m>`, unless you want to keep your website backup

✅ **Check:** **Your VPCs** shows only the default VPC again, and the cost card stops growing.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| "CIDR overlaps" when creating a subnet | Pick a range inside 10.100.0.0/16 that no other subnet uses. |
| Can't add `0.0.0.0/0 → IGW` | Attach the IGW to the VPC first. |
| IGW still shows *Detached* after attach | Press the refresh (🔄) button on the list. |
| SecureCRT: connection refused | web-sg has no SSH rule, or the instance isn't Running yet, or wrong port. Use the port on the Connect page. |
| SecureCRT: "no supported authentication methods" | Username must be `ubuntu`; choose the `.pem` under PublicKey → Properties. |
| SecureCRT: "Public-key authentication … for user ubuntu failed" | The instance was launched **without the Step 8 user data**, so Ubuntu refuses SecureCRT 8.1's SHA-1 RSA signature. Easiest: terminate and relaunch with the user data. Or log in another way (PowerShell `ssh -i <key>.pem -p 22xxx ubuntu@10.m.1.50`, or **Connect → EC2 Instance Connect**) and run the two lines from the user data with `sudo`. |
| SecureCRT file dialog doesn't show the `.pem` | It only lists `*.pub`. Type the full path of the `.pem` in **File name**. |
| `aws configure` / `aws s3` says AccessDenied or NoSuchBucket | The access key belongs to a different console account than the bucket. Use the key of the account you are signed in with. |
| Home page shows **403 Forbidden** | `/var/www/site/index.html` is missing. Restore it from S3 (12.7), or run the 12.2 `aws s3 sync` again. |
| S3 website: **403 Access Denied** | No bucket policy yet (10.2 step 5), or the policy's `Resource` names another bucket. It must be `arn:aws:s3:::<your bucket>/*`. |
| Saving the bucket policy fails: *blockPublicPolicy* | Block Public Access is still on: **Permissions → Block public access → Edit** → untick *Block all public access* → save, then save the policy again. |
| S3 website: **404** for everything, or *website hosting is not enabled* | **Properties → Static website hosting** must be **Enabled** with index document `index.html` (exact spelling). |
| S3 website loads without styles or pictures | The URL lost its trailing `/`, or the folders were uploaded as loose files. Objects must be `css/style.css`, `js/auth.js`, `UI-cloud/…`: delete and upload again with **Add folder**. |
| S3 website: a picture is missing | Names are case-sensitive: keep `c3.jpeg` and `w2.png` exactly as they are. |
| S3 website: Sign in just reloads the sign-in page | An old `js/auth.js` without the sandbox fix. Upload `js/auth.js` from this repo's `s3_website/` again. |
| `mysql` hangs from web-1 | db-sg source must be **web-sg**, and web-1 must use web-sg. |
| RDS stuck in *Creating* | First DB pulls the MySQL image. Check `docker ps` on the VM (conf.md §9). |
| Connect page says "simulated" | The VM's EC2 agent isn't running. On the VM: `cd ~/Rivan-Management-Console && docker compose ps`. |
| `apt-get install nginx` can't download | web-1 has no internet: it must be in `public-a` with a public IP, and `public-rt` must route `0.0.0.0/0` to the IGW. |
| No `80 → 22xxx` under Published ports | `web-sg` has no HTTP 80 rule, or web-1 has no public IP. Add the rule; the port appears after a few seconds. |
| Browser: site can't be reached | Wrong port, or nginx stopped: on web-1 `sudo service nginx status`, then `sudo service nginx start`. |
| `nginx -t` fails | A typo in the `tee` block. Run the `tee` block again (copy it in one piece) and check it with `cat`. |
| Pasted several lines, only the first ran | `apt-get` (and long pastes in SecureCRT) eat the following lines. Paste one command at a time. |
| `user.html` never asks for a password | The new config isn't loaded, or the old default site is still on: `ls /etc/nginx/sites-enabled` must list only `site`, then `sudo nginx -t && sudo service nginx restart`. |
| `aws s3 sync s3://forsale-…` says NoSuchBucket / AccessDenied | Wrong bucket name (check **S3 → Buckets**), or the access key belongs to another console account. |
| Shop loads without styles or pictures on web-1 | The copy is incomplete: `find /var/www/site -type f \| wc -l` must be 20. Run the 12.2 `aws s3 sync` again. |
| Signed in on the shop page, then a login box appears | That's nginx (the real lock) in front of `user.html` / `admin.html`. Log in as `juan` or `boss`. |
| Logged in as `juan`, can't switch to `boss` | Browsers remember Basic-auth logins. Close every private window and open a new one. |
| Site gone after stopping/starting web-1 | nginx isn't in `/etc/rivan/autostart`. Run the last line of 12.4. |
