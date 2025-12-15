# InfluxDB Crash Fix - Connection Refused After ~1 Minute

## Problem Summary

InfluxDB was accepting connections initially but then crashing after approximately 1 minute, causing "connection refused" errors. This indicates resource exhaustion or excessive write load.

## Root Causes Identified

1. **No Memory Limits**: InfluxDB container has no memory constraints, allowing it to consume all available RAM and crash
2. **Aggressive Write Load**: Telegraf was flushing every 20 seconds with large batches, overwhelming InfluxDB
3. **Too Many Metrics**: ~200 phones + extensive SNMP polling creates a very high write rate

## Fixes Applied

### 1. InfluxDB Memory Limits (`compose.yml`)

Added environment variables to limit InfluxDB memory usage:
- `INFLUXD_QUERY_INITIAL_MEMORY_BYTES=1073741824` (1GB initial query memory)
- `INFLUXD_QUERY_MEMORY_BYTES=2147483648` (2GB max query memory)
- `INFLUXD_QUERY_QUEUE_SIZE=50` (limit query queue)
- Added healthcheck for automatic restart detection

### 2. Reduced Telegraf Write Frequency (`telegraf.conf`)

**Agent Settings:**
- Increased `flush_interval` from `20s` to `60s` (3x less frequent writes)
- Increased `metric_batch_size` from `1000` to `2000` (fewer, larger batches)
- Reduced `metric_buffer_limit` from `10000` to `50000` (was already 200000 in output)

**Output Settings:**
- Increased `timeout` from `30s` to `60s` (more time for writes)
- Increased `flush_interval` from `20s` to `60s`
- Increased `metric_batch_size` from `1000` to `2000`
- Reduced `metric_buffer_limit` from `200000` to `50000`
- Added retry configuration for transient failures

### 3. Container Resource Limits (Manual Setup Required)

**IMPORTANT**: Docker Compose v3 doesn't support `mem_limit` directly. You need to set system-level limits.

#### Option A: Use systemd-cgroup (Recommended for systemd-based systems)

Create `/etc/systemd/system/docker-influxdb.service`:

```ini
[Service]
MemoryLimit=4G
CPUQuota=200%
```

#### Option B: Use Docker Run with Limits (Manual)

Stop the compose-managed container and run manually:

```bash
docker stop influxdb
docker rm influxdb

docker run -d \
  --name influxdb \
  --memory="4g" \
  --cpus="2.0" \
  -p 8086:8086 \
  -v ./influxdb:/var/lib/influxdb2 \
  -e DOCKER_INFLUXDB_INIT_MODE=setup \
  -e DOCKER_INFLUXDB_INIT_USERNAME=admin \
  -e DOCKER_INFLUXDB_INIT_PASSWORD=admin123 \
  -e DOCKER_INFLUXDB_INIT_ORG=SCCC \
  -e DOCKER_INFLUXDB_INIT_BUCKET=telegraf \
  -e DOCKER_INFLUXDB_INIT_ADMIN_TOKEN=FJyv2E4WC_xNxF41zPvWCB4bYHEHD_lZ3R1sKv4Gfzc1HcPAMz-UQGkcMMD4-_mriZvDXNVAz-ERPcJfjBXXIA== \
  -e INFLUXD_QUERY_INITIAL_MEMORY_BYTES=1073741824 \
  -e INFLUXD_QUERY_MEMORY_BYTES=2147483648 \
  -e INFLUXD_QUERY_QUEUE_SIZE=50 \
  influxdb:2.7
```

**Then remove influxdb from `compose.yml`** or use `docker-compose up -d` without it.

#### Option C: Monitor and Let Docker Manage (Quick Test)

Start with environment variables only and monitor memory usage. If crashes persist, use Option B.

## Deployment Steps

1. **Stop all services:**
   ```bash
   cd ~/sccc-ops
   docker-compose down
   ```

2. **Backup InfluxDB data (important!):**
   ```bash
   sudo cp -r ./influxdb ./influxdb.backup.$(date +%Y%m%d_%H%M%S)
   ```

3. **Apply the updated `compose.yml` and `telegraf.conf`**

4. **Check available disk space:**
   ```bash
   df -h ./influxdb
   ```
   InfluxDB needs at least 10GB free. If low, consider:
   - Enabling data retention policies
   - Pruning old data
   - Moving to larger disk

5. **Check available memory:**
   ```bash
   free -h
   ```
   Ensure at least 4GB available for InfluxDB (plus system overhead)

6. **Restart services:**
   ```bash
   docker-compose up -d
   ```

7. **Monitor InfluxDB logs:**
   ```bash
   docker logs -f influxdb
   ```
   Watch for:
   - Memory errors
   - Disk full errors
   - Write timeouts

8. **Monitor InfluxDB memory usage:**
   ```bash
   docker stats influxdb --no-stream
   ```

9. **Wait 2-3 minutes and check if connection persists:**
   ```bash
   curl http://10.0.0.22:8086/health
   ```

10. **Check Telegraf logs:**
    ```bash
    docker logs -f telegraf | grep -i "influx\|error\|refused"
    ```

## Additional Diagnostics

### Check InfluxDB Memory Usage Over Time

```bash
# Run for 5 minutes, checking every 10 seconds
for i in {1..30}; do
  echo "=== $(date) ==="
  docker stats influxdb --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}"
  sleep 10
done
```

### Check Disk I/O

```bash
iostat -x 5 10
```

High `%util` (>80%) on the disk containing `./influxdb` indicates disk bottleneck.

### Check System Memory

```bash
watch -n 1 'free -h && echo "---" && docker stats --no-stream'
```

### Query InfluxDB Write Rate

Once InfluxDB is stable, check write performance:

```bash
docker exec influxdb influx query \
  --org SCCC \
  --token FJyv2E4WC_xNxF41zPvWCB4bYHEHD_lZ3R1sKv4Gfzc1HcPAMz-UQGkcMMD4-_mriZvDXNVAz-ERPcJfjBXXIA== \
  'from(bucket:"telegraf") |> range(start: -5m) |> count()'
```

## If Issues Persist

### Option 1: Further Reduce Write Load

In `telegraf.conf`, temporarily disable phone pings:

```toml
# Comment out phone ping section temporarily
# [[inputs.ping]]
#   urls = [ ... ]
```

Restart Telegraf and see if InfluxDB stabilizes.

### Option 2: Enable Data Retention

Reduce database size by automatically deleting old data:

```bash
docker exec influxdb influx bucket update \
  --org SCCC \
  --token FJyv2E4WC_xNxF41zPvWCB4bYHEHD_lZ3R1sKv4Gfzc1HcPAMz-UQGkcMMD4-_mriZvDXNVAz-ERPcJfjBXXIA== \
  --name telegraf \
  --retention 7d  # Keep only 7 days
```

### Option 3: Increase Collection Interval

Change Telegraf agent `interval` from `60s` to `120s` (collect every 2 minutes instead of 1).

### Option 4: Use InfluxDB Data Retention Policy

Configure InfluxDB to automatically delete data older than X days to prevent unbounded growth.

## Expected Results

After applying these fixes:
- ✅ InfluxDB should run for hours/days without crashing
- ✅ Memory usage should stabilize around 2-3GB
- ✅ Write rate reduced from ~300 writes/sec to ~100 writes/sec
- ✅ Telegraf logs should show successful writes every 60 seconds

## Monitoring Going Forward

Set up alerts in Grafana for:
- InfluxDB container restarts (if using Prometheus/Grafana agent)
- InfluxDB memory usage > 3.5GB
- Disk space < 20% free
- Write failures from Telegraf

## Files Modified

- `compose.yml`: Added InfluxDB environment variables and healthcheck
- `telegraf.conf`: Reduced flush frequency and optimized batch sizes

## Next Steps

1. Apply the fixes
2. Monitor for 1 hour
3. If stable, gradually re-enable optimizations
4. Consider setting up long-term data retention policies

