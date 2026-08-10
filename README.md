# Hadoop + Hive in Docker (Apple Silicon & Windows/Intel)

A single-node Hadoop **3.4.3** (HDFS + YARN + MapReduce) + Hive **3.1.3** cluster in one
Docker container. Builds natively on **Apple Silicon (ARM64)** and **Windows/Intel (x86_64)** —
all compatibility fixes are already baked into the Dockerfile (guava, commons-collections,
commons-lang3, Java 8 runtime for Hive).

`docker compose up -d` and you have a working Hadoop cluster.

---

## What you need

- Docker Desktop (free)
- This repo cloned to your machine
- `SalesJan2009.csv`
- ~4 GB free disk, ~15 min for the first build

## Step 1 — Install Docker Desktop

**Windows 10/11:**
1. Download "Docker Desktop for Windows" (x86_64) from docker.com
2. It needs **WSL2** — the installer offers to enable it, or run this in **PowerShell as Administrator** and reboot:
   ```powershell
   wsl --install
   ```
3. If Docker complains about virtualization: enable "Virtualization Technology" in BIOS/UEFI
   (check: Task Manager → CPU → "Virtualization: Enabled")

**Mac:**
1. Apple menu → About This Mac → check the **Chip**
2. M1/M2/M3/M4 → download the **Apple Chip** version; Intel → **Intel Chip** version
3. Drag to Applications, launch, wait for the whale icon in the menu bar

**Verify (both):** open PowerShell (Windows) or Terminal (Mac):
```bash
docker --version
```

## Step 2 — Clone this repo

```bash
git clone https://github.com/karthikram-senthilvel/hadoop-docker.git
cd hadoop-docker
```

## Step 3 — Build and start the cluster

```bash
docker compose build    # FIRST TIME ONLY: 5-15 min, downloads ~1.5 GB
docker compose up -d
```

Wait ~60 seconds, then verify:
```bash
docker exec hadoop hdfs dfsadmin -report
```
✅ Look for `Live datanodes (1)`. If it errors → still starting, wait and retry.

Web UIs (bookmark these): **http://localhost:9870** (HDFS NameNode) and **http://localhost:8088** (YARN — your running jobs appear here)

## Step 4 — Load the dataset

```powershell
docker cp C:\Users\YOURNAME\Downloads\SalesJan2009.csv hadoop:/tmp/   # Windows
docker cp ~/Downloads/SalesJan2009.csv hadoop:/tmp/                  # Mac

docker exec hadoop bash -c "tr '\r' '\n' < /tmp/SalesJan2009.csv > /tmp/sales.csv && wc -l /tmp/sales.csv"
```
✅ Must print **998**. (The `tr` step fixes the file's old Mac line endings — skip it and Hive reads garbage.)

## Step 5 — Create the table

```bash
docker exec -it hadoop hive
```
⚠️ **Only ONE hive/beeline session at a time, ever** (see Troubleshooting #2).

```sql
CREATE TABLE sales (
  transaction_date STRING, product STRING, price INT,
  payment_type STRING, name STRING, city STRING,
  state STRING, country STRING, account_created STRING,
  last_login STRING, latitude DOUBLE, longitude DOUBLE
)
ROW FORMAT DELIMITED FIELDS TERMINATED BY ','
STORED AS TEXTFILE
TBLPROPERTIES ('skip.header.line.count'='1');

LOAD DATA LOCAL INPATH '/tmp/sales.csv' INTO TABLE sales;

SELECT COUNT(*) FROM sales;   -- ✅ must be 998
```

## Step 6 — Write and run YOUR OWN queries

Pick patterns from the course SQL→Hive cheat sheet and adapt them to the columns above.
Generic pattern:

```sql
SELECT <column>, COUNT(*) AS n          -- or SUM(price), AVG(price)...
FROM sales
WHERE <some filter>                      -- optional
GROUP BY <column>
HAVING n > <number>                      -- optional, filters AFTER grouping
ORDER BY n DESC
LIMIT 10;                                -- optional
```

Example (just a syntax demo — write your own!):

```sql
SELECT city, COUNT(*) AS num_sales
FROM sales
WHERE country = 'Germany'
GROUP BY city
ORDER BY num_sales DESC
LIMIT 10;
```

💡 Speed tip for small data — run this first in your session: `SET hive.exec.mode.local.auto=true;`

💡 Pretty boxed output — use `beeline` instead of `hive`:
```bash
docker exec -it hadoop beeline -u jdbc:hive2:// --outputformat=table
```

💡 Word tip: paste the result into Word → Insert → Table → **Convert Text to Table** → separator: Tabs.

## Troubleshooting (everyone hits these)

| # | Symptom | Cause → Fix |
|---|---|---|
| 1 | Commands error right after `up -d` | NameNode still starting → wait 30–60s, retry |
| 2 | `Unable to instantiate ...MetaStoreClient` | Another hive/beeline session is open (only one allowed) → `docker exec hadoop pkill -f -e 'CliDriver\|Beeline'` |
| 3 | Counts are exactly **double** | You ran `LOAD DATA` twice → `DROP TABLE sales;` then redo Step 5 once |
| 4 | `Invalid path '/tmp/sales.csv'` | Container was restarted, file lost → redo Step 4 |
| 5 | `Unable to load native-hadoop library` warning | Harmless — ignore it |

## Daily routine

```bash
cd hadoop-docker
docker compose up -d     # start (data persists)
docker compose down      # stop when done
docker compose down -v   # ⚠️ stop + DELETE all data (fresh start)
```

## Web-based query UI: Zeppelin

A browser notebook (http://localhost:8080) is included and pre-wired to Hive.
It **defaults to the `jdbc` (Hive) interpreter**, so you can type SQL directly
in a note without any `%`-prefix.

1. Click **Create new note**, give it a name
2. Paste SQL (e.g. `SELECT * FROM sales LIMIT 10;`)
3. Click **Run** — results appear as a table (with optional bar-chart view)

> Zeppelin uses HiveServer2, so with it running the standalone `hive` CLI is
> unavailable — use Zeppelin, or `beeline -u jdbc:hive2://localhost:10000`.

## What's inside

| File | Purpose |
|---|---|
| `Dockerfile` | Hadoop 3.4.3 + Hive 3.1.3 + Java 8/11, all version-conflict fixes included |
| `docker-compose.yml` | One container, ports 9870/8088/9000/9864/8042, named volume for data |
| `entrypoint.sh` | Formats NameNode on first run, starts all 4 daemons, streams logs |
| `config/*.xml` | Hadoop + Hive configuration (pseudo-distributed single node) |
| `zeppelin/` | Zeppelin notebook (browser UI) with Hive JDBC driver + config |
