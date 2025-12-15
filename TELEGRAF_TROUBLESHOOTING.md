# Telegraf Troubleshooting Guide

## Current Issues Identified

### 1. CRITICAL: InfluxDB Connection Refused

**Error:**
```
dial tcp 10.0.0.22:8086: connect: connection refused
```

**Impact:** No data is being written to InfluxDB. All queries will return no results.

**Troubleshooting Steps:**

1. **Check if InfluxDB container is running:**
   ```bash
   docker ps | grep influxdb
   ```

2. **Check InfluxDB logs:**
   ```bash
   docker logs influxdb --tail 50
   ```

3. **Check InfluxDB health endpoint:**
   ```bash
   curl http://10.0.0.22:8086/health
   ```

4. **Verify network connectivity from Telegraf container:**
   ```bash
   docker exec telegraf ping -c 3 10.0.0.22
   docker exec telegraf nc -zv 10.0.0.22 8086
   ```

5. **If InfluxDB is stopped, restart it:**
   ```bash
   docker start influxdb
   # or
   docker-compose restart influxdb
   ```

6. **Check Docker network connectivity:**
   ```bash
   docker network inspect bridge | grep -A 5 "Containers"
   ```

**Possible Causes:**
- InfluxDB container stopped/crashed
- InfluxDB not accessible on that IP/port
- Docker network issue
- Firewall blocking connection

---

### 2. SNMP Timeout: Device 10.30.16.1

**Error:**
```
Error in plugin: agent udp://10.30.16.1:161: request timeout (after 2 retries)
```

**Impact:** Cannot collect SNMP data from this device (swa-t122).

**Solutions:**

#### Option A: Remove Temporarily (Recommended)

Remove the device from SNMP polling until connectivity is restored:

Edit `telegraf.conf` and remove `"udp://10.30.16.1:161"` from the agents list.

#### Option B: Increase Timeout/Retries

Add device-specific configuration with longer timeout:

```toml
[[inputs.snmp]]
  agents = ["udp://10.30.16.1:161"]
  timeout = "10s"  # Increase from 5s
  retries = 1      # Reduce retries to fail faster
  # ... rest of config
```

#### Option C: Verify Device Connectivity

```bash
# Test SNMP from host
snmpget -v3 -l authPriv -u MonitorUser -a SHA -A "SecureAuth123" -x AES -X "SecurePriv456" 10.30.16.1 1.3.6.1.2.1.1.5.0

# Test ping
ping -c 3 10.30.16.1
```

**Possible Causes:**
- Device offline or unreachable
- Network routing issue
- SNMP service not running on device
- Firewall/ACL blocking SNMP
- Device overloaded (slow to respond)

---

### 3. Phone Ping Collection Performance

**Status:** ✅ RESOLVED

The phone ping interval has been increased to 60s. No more warnings should appear after restart.

**Current Configuration:**
- Interval: 60s
- Timeout: 1.5s
- Count: 1 packet per ping
- ~200 phones being monitored

---

## Quick Fix Commands

### Restart All Services
```bash
cd ~/sccc-ops
docker-compose restart
```

### Check All Container Status
```bash
docker-compose ps
```

### Check InfluxDB Status
```bash
docker logs influxdb --tail 20
docker exec influxdb influx ping
```

### Verify Telegraf Can Reach InfluxDB
```bash
docker exec telegraf curl -v http://10.0.0.22:8086/health
```

---

## Next Steps

1. **Fix InfluxDB connection** (CRITICAL - must be done first)
2. **Verify phone ping data is being written** once InfluxDB is accessible
3. **Address SNMP timeout** for device 10.30.16.1 (remove or fix connectivity)

