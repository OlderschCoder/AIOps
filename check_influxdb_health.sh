#!/bin/bash
# Quick health check script for InfluxDB stability

echo "========================================="
echo "InfluxDB Health Check"
echo "========================================="
echo ""

# Check if container is running
echo "1. Container Status:"
if docker ps | grep -q influxdb; then
    echo "   ✅ InfluxDB container is running"
    docker ps --filter "name=influxdb" --format "   Container ID: {{.ID}}\n   Status: {{.Status}}"
else
    echo "   ❌ InfluxDB container is NOT running"
    echo "   Attempting to check stopped container..."
    docker ps -a --filter "name=influxdb" --format "   Container ID: {{.ID}}\n   Status: {{.Status}}"
    exit 1
fi

echo ""
echo "2. Container Resource Usage:"
docker stats influxdb --no-stream --format "   CPU: {{.CPUPerc}}\n   Memory: {{.MemUsage}} ({{.MemPerc}})\n   Network I/O: {{.NetIO}}\n   Block I/O: {{.BlockIO}}"

echo ""
echo "3. Health Endpoint:"
HEALTH_RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.22:8086/health 2>/dev/null)
if [ "$HEALTH_RESPONSE" == "200" ]; then
    echo "   ✅ Health endpoint responding (HTTP $HEALTH_RESPONSE)"
    curl -s http://10.0.0.22:8086/health | python3 -m json.tool 2>/dev/null || curl -s http://10.0.0.22:8086/health
else
    echo "   ❌ Health endpoint not responding (HTTP $HEALTH_RESPONSE)"
fi

echo ""
echo "4. Recent Logs (last 20 lines, errors only):"
docker logs influxdb --tail 50 2>&1 | grep -i "error\|fatal\|panic\|oom\|killed\|refused" | tail -5
if [ $? -ne 0 ]; then
    echo "   ✅ No recent errors in logs"
fi

echo ""
echo "5. Memory Usage Over Last 5 Minutes:"
echo "   Collecting data (this will take 30 seconds)..."
for i in {1..6}; do
    MEM_USAGE=$(docker stats influxdb --no-stream --format "{{.MemUsage}}" 2>/dev/null | awk '{print $1}')
    MEM_PERC=$(docker stats influxdb --no-stream --format "{{.MemPerc}}" 2>/dev/null)
    echo "   $(date +%H:%M:%S): $MEM_USAGE ($MEM_PERC)"
    if [ $i -lt 6 ]; then
        sleep 5
    fi
done

echo ""
echo "6. Disk Space for InfluxDB Data:"
if [ -d "./influxdb" ]; then
    df -h ./influxdb | tail -1 | awk '{print "   Used: " $3 " / " $2 " (" $5 ")"}'
    DU_SIZE=$(du -sh ./influxdb 2>/dev/null | awk '{print $1}')
    echo "   Database size: $DU_SIZE"
else
    echo "   ⚠️  InfluxDB data directory not found at ./influxdb"
fi

echo ""
echo "7. Connection Test from Telegraf Container:"
if docker ps | grep -q telegraf; then
    if docker exec telegraf curl -s -o /dev/null -w "%{http_code}" http://10.0.0.22:8086/health 2>/dev/null | grep -q "200"; then
        echo "   ✅ Telegraf can reach InfluxDB"
    else
        echo "   ❌ Telegraf cannot reach InfluxDB"
    fi
else
    echo "   ⚠️  Telegraf container not running"
fi

echo ""
echo "========================================="
echo "Check complete at $(date)"
echo "========================================="

