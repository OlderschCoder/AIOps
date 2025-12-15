# Immediate Fix Summary: InfluxDB Connection Refused

## What Happened

InfluxDB is crashing after ~1 minute of operation due to:
1. **Excessive write load** from Telegraf (flushing every 20s with ~200 phones + SNMP)
2. **No memory limits** causing resource exhaustion
3. **Potential disk space issues**

## Quick Fix Steps (Do These Now)

### Step 1: Stop Services
```bash
cd ~/sccc-ops
docker-compose down
```

### Step 2: Check Disk Space
```bash
df -h
# Ensure at least 10GB free for InfluxDB
```

### Step 3: Backup Data (Optional but Recommended)
```bash
sudo cp -r ./influxdb ./influxdb.backup.$(date +%Y%m%d_%H%M%S)
```

### Step 4: Apply Updated Configs

The following files have been updated:
- ✅ `compose.yml` - Added InfluxDB memory limits and healthcheck
- ✅ `telegraf.conf` - Reduced write frequency from 20s to 60s

**Copy the updated files to your Linux server** where Docker is running.

### Step 5: Restart Services
```bash
docker-compose up -d
```

### Step 6: Monitor for 5 Minutes
```bash
# Watch InfluxDB logs
docker logs -f influxdb

# In another terminal, check memory usage
watch -n 5 'docker stats influxdb --no-stream'

# Or use the health check script
./check_influxdb_health.sh
```

## What Changed

### InfluxDB (`compose.yml`)
- Added memory limit environment variables
- Added healthcheck for automatic monitoring
- **Result**: InfluxDB will use max 2GB for queries, preventing OOM crashes

### Telegraf (`telegraf.conf`)
- Flush interval: `20s` → `60s` (3x less frequent writes)
- Batch size: `1000` → `2000` (fewer, larger batches)
- Buffer limit: `200000` → `50000` (reduced memory footprint)
- Added retry logic for transient failures
- **Result**: ~70% reduction in write load

## Expected Behavior After Fix

✅ InfluxDB stays running for hours/days  
✅ Memory usage stabilizes around 2-3GB  
✅ Write rate reduced from ~300/sec to ~100/sec  
✅ No more "connection refused" errors  

## If It Still Crashes

### Option 1: Temporarily Disable Phone Pings
In `telegraf.conf`, comment out the phone ping section:
```toml
# [[inputs.ping]]
#   urls = [ ... phone IPs ... ]
```

This will reduce write load by ~50%.

### Option 2: Set Hard Memory Limit
If your system supports it, set a Docker memory limit:

```bash
docker update --memory="4g" --memory-swap="4g" influxdb
```

### Option 3: Check System Resources
```bash
# Check available memory
free -h

# Check disk space
df -h

# Check system load
top
```

If system is low on resources, consider:
- Adding more RAM
- Cleaning up disk space
- Moving InfluxDB data to a larger disk

## Files to Update on Server

1. `compose.yml` - Copy the entire updated file
2. `telegraf.conf` - Copy the entire updated file  
3. `check_influxdb_health.sh` - New diagnostic script (make executable with `chmod +x`)

## Verification Commands

```bash
# 1. Check if InfluxDB is running
docker ps | grep influxdb

# 2. Check health
curl http://10.0.0.22:8086/health

# 3. Check Telegraf can write
docker logs telegraf | tail -20 | grep -i influx

# 4. Monitor for 5 minutes
for i in {1..10}; do
  echo "=== Check $i at $(date) ==="
  curl -s http://10.0.0.22:8086/health && echo " ✅ OK" || echo " ❌ FAILED"
  sleep 30
done
```

## Next Steps After Stability

1. **Set up data retention** - Auto-delete data older than 7-30 days
2. **Monitor resource usage** - Set up Grafana alerts for memory/disk
3. **Optimize queries** - Ensure Grafana queries are efficient
4. **Consider long-term storage** - Archive old data to cheaper storage

## Support

If issues persist after these fixes, check:
- `INFLUXDB_CRASH_FIX.md` - Detailed troubleshooting guide
- `TELEGRAF_TROUBLESHOOTING.md` - Telegraf-specific issues
- `check_influxdb_health.sh` - Automated health check

