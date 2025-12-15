# Docker Compose Startup Troubleshooting

## Issue: Not All Services Starting

If `docker compose up` doesn't start all three services (influxdb, telegraf, grafana), follow these steps:

## Changes Made

### 1. Fixed `depends_on` for Telegraf
- Changed from simple dependency to explicit `service_started` condition
- This prevents Telegraf from waiting for InfluxDB healthcheck to pass
- Telegraf will start as soon as InfluxDB container starts (not when it's healthy)

### 2. Simplified Healthcheck
- Changed healthcheck command to use `influx ping`
- If this still causes issues, see "Option 1" below to remove healthcheck

## Troubleshooting Steps

### Step 1: Check Container Status

```bash
docker compose ps
```

This shows which services are running and which have failed.

### Step 2: Check Logs

```bash
# Check all logs
docker compose logs

# Check specific service
docker compose logs influxdb
docker compose logs telegraf
docker compose logs grafana

# Follow logs in real-time
docker compose logs -f
```

### Step 3: Common Issues

#### Issue A: Healthcheck Failing

**Symptom:** InfluxDB starts but healthcheck keeps failing

**Solution:** Remove or simplify the healthcheck (see Option 1 below)

#### Issue B: Volume Permissions

**Symptom:** Permission denied errors in logs

**Solution:**
```bash
# Fix permissions on Linux
sudo chown -R 1000:1000 ./influxdb ./grafana
# Or run with correct user
```

#### Issue C: Port Already in Use

**Symptom:** `port is already allocated` error

**Solution:**
```bash
# Find what's using the port
sudo netstat -tlnp | grep 8086  # InfluxDB
sudo netstat -tlnp | grep 3000  # Grafana

# Stop conflicting containers
docker ps
docker stop <container_id>
```

#### Issue D: Network Mode Conflict

**Symptom:** Telegraf can't access InfluxDB

**Solution:** This is expected - Telegraf uses `host` networking, so it accesses InfluxDB at `10.0.0.22:8086` (your server IP), not `localhost`.

#### Issue E: Config File Not Found

**Symptom:** `file not found` for telegraf.conf

**Solution:** Verify the path in compose.yml matches your directory structure:
```bash
ls -la ./telegraf/telegraf.conf
```

## Quick Fixes

### Option 1: Remove Healthcheck (Simplest)

If healthcheck is causing issues, comment it out in `compose.yml`:

```yaml
    restart: unless-stopped

    # healthcheck:
    #   test: ["CMD-SHELL", "influx ping || exit 1"]
    #   interval: 15s
    #   timeout: 5s
    #   retries: 3
    #   start_period: 30s
```

### Option 2: Use Simpler Healthcheck

Replace the healthcheck with a basic test:

```yaml
    healthcheck:
      test: ["CMD-SHELL", "exec 3<>/dev/tcp/localhost/8086 && echo -e 'GET /health HTTP/1.0\r\n\r\n' >&3 && cat <&3 | grep -q OK || exit 1"]
      interval: 15s
      timeout: 5s
      retries: 3
      start_period: 30s
```

Or even simpler - just check if port is open:

```yaml
    healthcheck:
      test: ["CMD-SHELL", "nc -z localhost 8086 || exit 1"]
      interval: 15s
      timeout: 5s
      retries: 3
      start_period: 30s
```

### Option 3: Start Services Individually

If all else fails, start them one at a time:

```bash
# Start InfluxDB first
docker compose up -d influxdb

# Wait 10 seconds
sleep 10

# Start Grafana
docker compose up -d grafana

# Start Telegraf (depends on InfluxDB)
docker compose up -d telegraf

# Check status
docker compose ps
```

## Verification

After services start, verify they're working:

```bash
# Check all containers are running
docker compose ps
# Should show "Up" status for all three

# Check InfluxDB health
curl http://10.0.0.22:8086/health
# Should return: {"status":"ok"}

# Check Grafana
curl http://localhost:3000/api/health
# Should return: {"commit":"...","database":"ok",...}

# Check Telegraf logs for errors
docker compose logs telegraf | tail -20
# Should not show connection refused errors
```

## Recommended Fix

**If healthcheck is the problem, use Option 1 (remove it).** The healthcheck is optional and mainly useful for automatic restart on failure. Since you have `restart: unless-stopped`, the container will restart if it crashes anyway.

## Next Steps

1. Try removing the healthcheck first (Option 1)
2. If that doesn't work, check logs (Step 2)
3. If still failing, try starting services individually (Option 3)
4. Share the error messages/logs for further troubleshooting





