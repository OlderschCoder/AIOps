# IP Phone Ping Monitoring - Grafana Visualization

## Overview
This document provides Flux queries for visualizing Cisco IP phone ping monitoring data collected by Telegraf.

## Quick Diagnostic Query

**If you're getting EOF errors, start with this simple query to verify connectivity:**

```flux
from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) => r._measurement == "ping")
  |> limit(n: 5)
```

This should return 5 ping records. If this fails with EOF:
1. Check InfluxDB is running: `docker ps | grep influxdb`
2. Check InfluxDB logs: `docker logs influxdb`
3. Verify network connectivity to `10.0.0.22:8086`
4. Check Grafana datasource configuration

## Data Structure
- **Measurement**: `ping`
- **Fields**: `percent_packet_loss`, `average_response_ms`, `packets_transmitted`, `packets_received`
- **Tags**: `url` (phone IP address)
- **Note**: Phone pings are identified by the absence of the `monitoring_type` tag (building switches have `monitoring_type = "building_connectivity"`)

---

## Query 1: Phone Status Overview by Building

Shows **ALL buildings** in a single table with online/offline counts. This query returns all buildings without requiring any selection.

**Note**: Only phones with data less than 1.5 minutes old are counted. Phones are considered "offline" only if packet loss is 100% (complete failure).

```flux
import "strings"

// Map IP subnets to building names
getBuilding = (ip) => {
  ipParts = strings.split(v: ip, t: ".")
  firstOctet = int(v: ipParts[0])
  secondOctet = int(v: ipParts[1])
  thirdOctet = int(v: ipParts[2])
  
  // 10.30.1.x — Hobble Building/segment A
  building = if firstOctet == 10 and secondOctet == 30 and thirdOctet == 1 then "Hobble Building (Segment A)"
    // 10.30.2.x — Hobble Building/segment B
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 2 then "Hobble Building (Segment B)"
    // 10.30.3.x — Student Union
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 3 then "Student Union"
    // 10.30.4.x — Building/segment D
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 4 then "Building D"
    // 10.30.5.x — Cosmetology
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 5 then "Cosmetology"
    // 10.30.6.x — Building/segment F
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 6 then "Building F"
    // 10.30.7.x — Building/segment G
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 7 then "Student Housing"
    // 10.30.10.x — Segment
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 10 then "Segment 10"
    // 10.30.13.x — ALC
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 13 then "ALC"
    // 10.30.15.x — Tech Building
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 15 then "Tech Building"
    // 10.30.16.x — Tech Building (voice/data SVI)
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 16 then "Tech Building"
    // 10.30.17.x — Tech Building
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 17 then "Tech Building"
    // 10.30.19.x — Segment
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 19 then "Segment 19"
    // 10.30.22.x — Allied Health
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 22 then "Allied Health"
    // 10.30.75.x — Segment
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 75 then "Segment 75"
    // 10.40.4.x — Segment
    else if firstOctet == 10 and secondOctet == 40 and thirdOctet == 4 then "Segment 10.40.4"
    // 10.50.2.x — Off-campus / special site
    else if firstOctet == 10 and secondOctet == 50 and thirdOctet == 2 then "Off-Campus / GED ALC"
    // 10.70.1.x — Segment
    else if firstOctet == 10 and secondOctet == 70 and thirdOctet == 1 then "Segment 10.70.1"
    // 10.70.2.x — Segment
    else if firstOctet == 10 and secondOctet == 70 and thirdOctet == 2 then "Segment 10.70.2"
    // 10.70.73.x — Segment
    else if firstOctet == 10 and secondOctet == 70 and thirdOctet == 73 then "Segment 10.70.73"
    // 10.80.1.x — Remote site 1
    else if firstOctet == 10 and secondOctet == 80 and thirdOctet == 1 then "Remote Site 1"
    // 10.80.16.x — Facilities / Maintenance
    else if firstOctet == 10 and secondOctet == 80 and thirdOctet == 16 then "Facilities / Maintenance"
    // 10.80.33.x — Remote site 3
    else if firstOctet == 10 and secondOctet == 80 and thirdOctet == 33 then "Remote Site 3"
    // 172.20.1.x — Separate routed segment
    else if firstOctet == 172 and secondOctet == 20 and thirdOctet == 1 then "Routed Segment 172.20.1"
    // 192.168.0.x — Lab / test
    else if firstOctet == 192 and secondOctet == 168 and thirdOctet == 0 then "Lab / Test"
    else "Unknown"
  
  return building
}

from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type
  )
  |> filter(fn: (r) =>
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> map(fn: (r) => {
    age_sec = float(v: uint(v: now()) - uint(v: r._time)) / 1000000000.0
    age_minutes = age_sec / 60.0
    
    building = getBuilding(ip: r.url)
    
    // Only count phones with fresh data (less than 1.5 minutes old since ping interval is 30s)
    // Phones are online if packet loss < 100% and data is fresh
    // Consider offline only if packet loss is 100% (complete failure) AND data is fresh
    isOnline = if age_minutes < 1.5 and r._value < 100.0 then 1.0 else 0.0
    isOffline = if age_minutes < 1.5 and r._value >= 100.0 then 1.0 else 0.0
    
    return {
      Building: building,
      PhoneIP: r.url,
      PacketLoss: r._value,
      AgeMinutes: age_minutes,
      Online: isOnline,
      Offline: isOffline,
      _time: r._time
    }
  })
  // Filter out phones with stale data (older than 1.5 minutes) - exclude them from counts
  |> filter(fn: (r) => r.AgeMinutes < 1.5)
  |> group(columns: ["Building"])
  |> reduce(
    identity: { Building: "", Total: 0.0, Online: 0.0, Offline: 0.0 },
    fn: (r, accumulator) => ({
      Building: r.Building,
      Total: accumulator.Total + 1.0,
      Online: accumulator.Online + r.Online,
      Offline: accumulator.Offline + r.Offline
    })
  )
  |> group()
  |> map(fn: (r) => ({
    Building: r.Building,
    Online: r.Online,
    Offline: r.Offline
  }))
  |> sort(columns: ["Building"])
```

### Debug Query: See Packet Loss Values

If you're seeing unexpected offline counts, use this query to see the actual packet loss values and data age:

```flux
import "strings"

from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> map(fn: (r) => {
    age_sec = float(v: uint(v: now()) - uint(v: r._time)) / 1000000000.0
    age_minutes = age_sec / 60.0
    
    return {
      PhoneIP: r.url,
      PacketLoss: r._value,
      AgeMinutes: age_minutes,
      Status: if age_minutes < 1.5 and r._value < 100.0 then "Online" else "Check"
    }
  })
  |> filter(fn: (r) => r.PacketLoss > 0.0 or r.AgeMinutes >= 1.5)
  |> sort(columns: ["PacketLoss"], desc: true)
```

This will show phones with packet loss > 0% or stale data so you can verify why they might be showing as offline.

---

## Query 2: Phone Status Table (Individual Phones)

Shows individual phone status with response times and packet loss.

```flux
import "strings"

// Complete phone name mapping from IP addresses
getPhoneName = (ip) => {
  phoneName = if ip == "10.30.1.237" then "Alaina Rice"
    else if ip == "10.30.1.236" then "Alex Groves"
    else if ip == "10.30.1.228" then "Alma Avalos"
    else if ip == "10.30.1.246" then "Amy J. Bridenstine"
    else if ip == "10.30.1.196" then "Amy R. Thompson"
    else if ip == "10.30.1.203" then "Barbara C. Feese"
    else if ip == "10.30.1.41" then "Bonnie D. Merrihew"
    else if ip == "10.30.1.140" then "Casandra A. Norin"
    else if ip == "10.30.1.164" then "Chudamani S. Prakash"
    else if ip == "10.30.1.214" then "Corey A. Mein"
    else if ip == "10.30.1.145" then "Darrin R. Hook"
    else if ip == "10.30.1.243" then "Dora Hernandez-Silerio"
    else if ip == "10.30.1.211" then "Emery V. Swagerty"
    else if ip == "10.30.1.195" then "Erika L. Espinoza"
    else if ip == "10.30.1.189" then "Heather D. Hannah"
    else if ip == "10.30.1.215" then "Illia Ivanov"
    else if ip == "10.30.1.230" then "Jamie N. Francis"
    else if ip == "10.30.1.201" then "Joel S. Figgs"
    else if ip == "10.30.1.194" then "Kearston J. McCain"
    else if ip == "10.30.1.218" then "Kerry Kassabaum"
    else if ip == "10.30.1.227" then "Laura Rosales"
    else if ip == "10.30.1.191" then "Leslie E. Smith"
    else if ip == "10.30.1.232" then "Library Front Desk"
    else if ip == "10.30.1.117" then "Margaret Thompson"
    else if ip == "10.30.1.200" then "Maria Magdalena Lopez"
    else if ip == "10.30.1.33" then "Mark W. Merrihew"
    else if ip == "10.30.1.143" then "Mary A. Nagell"
    else if ip == "10.30.1.202" then "Megan L. Escobar"
    else if ip == "10.30.1.49" then "Miles C. Rothlisberger"
    else if ip == "10.30.1.119" then "Nam Tran"
    else if ip == "10.30.1.51" then "Nathan D. Bussen"
    else if ip == "10.30.1.199" then "Nichol Frazier"
    else if ip == "10.30.1.125" then "Phillip Lee"
    else if ip == "10.30.1.127" then "Rachel C. Coleman"
    else if ip == "10.30.1.188" then "Ruth E. Rivera / Susan G. Ingland"
    else if ip == "10.30.1.42" then "Security Office"
    else if ip == "10.30.1.192" then "Sharon L. Nickelson"
    else if ip == "10.30.1.193" then "Sherelle W. Lee"
    else if ip == "10.30.1.158" then "Stephanie Heger"
    else if ip == "10.30.1.22" then "Teresa L. Wehmeier"
    else if ip == "10.30.1.190" then "Ty A. Hughbanks"
    else if ip == "10.30.1.36" then "William J. Bryan"
    else if ip == "10.30.2.243" then "Ailyn Martinez"
    else if ip == "10.30.2.174" then "Alli K. Lyon"
    else if ip == "10.30.2.150" then "Amy M. Knudsen"
    else if ip == "10.30.2.141" then "Board Room"
    else if ip == "10.30.2.245" then "Brad W. Bennett"
    else if ip == "10.30.2.241" then "Ed Hall"
    else if ip == "10.30.2.232" then "Elizabeth A. Dominguez"
    else if ip == "10.30.2.190" then "Elizabeth M. Wakefield"
    else if ip == "10.30.2.129" then "Hanh Brockett"
    else if ip == "10.30.2.143" then "Hiran V. Gunasekara"
    else if ip == "10.30.2.122" then "Jeanne D. Beer"
    else if ip == "10.30.2.108" then "Jonathan K. Wilson"
    else if ip == "10.30.2.235" then "Lara J. Maxwell"
    else if ip == "10.30.2.223" then "Linsey Carter"
    else if ip == "10.30.2.175" then "Lizette Avalos Morales"
    else if ip == "10.30.2.120" then "Luke Dowell"
    else if ip == "10.30.2.244" then "Maddie Day"
    else if ip == "10.30.2.224" then "Megan E. Bryan"
    else if ip == "10.30.2.228" then "Melissa Hardman"
    else if ip == "10.30.2.242" then "Steffani D. Martinez"
    else if ip == "10.30.2.249" then "Teresa J. Troutner"
    else if ip == "10.70.1.25" then "Jason D. Pete"
    else if ip == "10.70.1.54" then "Mark Bojeun"
    else if ip == "10.70.2.40" then "Leanne M. Nay"
    else if ip == "10.70.1.24" then "Tracy S. Murray"
    else if ip == "10.70.73.81" then "Mackenzie K. Farmer"
    else if ip == "10.30.15.39" then "Cecil O. Stoll"
    else if ip == "10.30.3.179" then "Bookstore"
    else if ip == "10.30.3.232" then "Brandee N. Good"
    else if ip == "10.30.3.225" then "Charity A. Horinek"
    else if ip == "10.30.3.226" then "Foundation Alumni"
    else if ip == "10.30.3.223" then "Great Western Dining"
    else if ip == "10.30.3.222" then "Liz Hill"
    else if ip == "10.30.3.237" then "Madelyn M. Sander"
    else if ip == "10.30.3.162" then "Magdalena Rivera"
    else if ip == "10.30.3.224" then "Susana L. Rodriguez"
    else if ip == "10.30.3.177" then "Teresa Randle"
    else if ip == "10.30.3.228" then "Trey Burnett"
    else if ip == "10.30.3.236" then "Wade Lyon"
    else if ip == "10.30.3.238" then "Wellness Center Front Desk"
    else if ip == "10.30.4.223" then "Claire E. Thompson"
    else if ip == "10.30.4.215" then "Dustin Farmer"
    else if ip == "10.30.4.243" then "Gina Moore"
    else if ip == "10.30.4.244" then "Joy D. Jacquart"
    else if ip == "10.30.4.231" then "Russ R. Reglin"
    else if ip == "10.30.4.249" then "Sherry L. Moentmann"
    else if ip == "10.30.5.237" then "Cosmetology Front Desk"
    else if ip == "10.30.5.238" then "Geddy Martinez"
    else if ip == "10.30.5.239" then "Marlen Gallegos"
    else if ip == "10.30.5.240" then "Mayra K. Hernandez"
    else if ip == "10.30.6.241" then "Rachael Sirek-Milashoski"
    else if ip == "10.30.6.238" then "Will Milashoski"
    else if ip == "10.30.7.248" then "Student Housing Front Desk"
    else if ip == "10.30.10.29" then "Drew Gilmore"
    else if ip == "10.30.13.68" then "Katie L. Reck"
    else if ip == "10.30.15.52" then "Kansas Works2"
    else if ip == "10.30.15.50" then "Lexi D. Honey"
    else if ip == "10.30.16.136" then "Ed Poley"
    else if ip == "10.30.16.133" then "Jennifer R. Farmer"
    else if ip == "10.30.16.135" then "Kansas Works"
    else if ip == "10.30.16.137" then "Manuel Bustillos"
    else if ip == "10.30.16.131" then "Norma Jean Dodge"
    else if ip == "10.30.16.132" then "Sarah E. Thompson"
    else if ip == "10.30.16.69" then "Susan G."
    else if ip == "10.30.17.80" then "George W. McNitt"
    else if ip == "10.30.17.82" then "Jerad Noble"
    else if ip == "10.30.17.78" then "Tim A. Meyeres"
    else if ip == "10.30.19.39" then "Michael S. Dowling"
    else if ip == "10.30.22.27" then "Arlette Austin"
    else if ip == "10.30.22.47" then "Dania Y. Gonzalez"
    else if ip == "10.30.22.53" then "Dondie K. Rodgers"
    else if ip == "10.30.22.29" then "Jamie M. Williams"
    else if ip == "10.30.22.28" then "Janae Zachary"
    else if ip == "10.30.22.55" then "Julie M. Hawks Baugh"
    else if ip == "10.30.22.35" then "Martha L. Musgrave"
    else if ip == "10.30.22.34" then "Melissa D. Emery"
    else if ip == "10.30.22.52" then "Melissa Parker"
    else if ip == "10.30.22.36" then "Sheryl Edwards"
    else if ip == "10.30.22.32" then "Susan G. Ingland"
    else if ip == "10.30.22.31" then "Travess D. Funk"
    else if ip == "10.30.75.203" then "Elizabeth M. Wakefield"
    else if ip == "10.40.4.223" then "Amber D. Jones"
    else if ip == "10.50.2.55" then "Bill R. Asmussen"
    else if ip == "10.50.2.54" then "GED ALC"
    else if ip == "10.50.2.90" then "Ilse Cambron"
    else if ip == "10.80.1.115" then "Dave L. Ratzlaff"
    else if ip == "10.80.1.172" then "Elier A. Nunez"
    else if ip == "10.80.1.127" then "Hector Norez"
    else if ip == "10.80.1.124" then "Manny M. Jimenez"
    else if ip == "10.80.16.44" then "Josh K. Tucker"
    else if ip == "10.80.16.45" then "Patty Volden"
    else if ip == "10.80.16.41" then "Randy H. Johnson"
    else if ip == "10.80.16.46" then "Rebecca Guthrie"
    else if ip == "10.80.33.181" then "Wellness Center Pool"
    else if ip == "172.20.1.52" then "Tracy M. Compaan"
    else if ip == "192.168.0.109" then "John Test Phone"
    else ip  // Fallback to IP if not mapped
  
  return phoneName
}

// Get building from IP subnet
getBuilding = (ip) => {
  ipParts = strings.split(v: ip, t: ".")
  firstOctet = int(v: ipParts[0])
  secondOctet = int(v: ipParts[1])
  thirdOctet = int(v: ipParts[2])
  
  building = if firstOctet == 10 and secondOctet == 30 and thirdOctet == 1 then "Hobble (A)"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 2 then "Hobble (B)"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 3 then "Student Union"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 4 then "Building D"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 5 then "Cosmetology"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 6 then "Building F"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 7 then "Student Housing"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 15 then "Tech Building"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 16 then "Tech Building"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 17 then "Tech Building"
    else if firstOctet == 10 and secondOctet == 30 and thirdOctet == 22 then "Allied Health"
    else if firstOctet == 10 and secondOctet == 50 and thirdOctet == 2 then "Off-Campus"
    else if firstOctet == 10 and secondOctet == 80 and thirdOctet == 1 then "Remote Site 1"
    else if firstOctet == 10 and secondOctet == 80 and thirdOctet == 16 then "Facilities"
    else if firstOctet == 10 and secondOctet == 80 and thirdOctet == 33 then "Remote Site 3"
    else "Other"
  
  return building
}

// Get packet loss
packetLoss = from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()

// Get average response time
responseTime = from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    (r._field == "average_response_ms" or r._field == "rtt_avg")
  )
  |> group(columns: ["url"])
  |> last()
  |> map(fn: (r) => ({
    url: r.url,
    response_ms: if r._field == "rtt_avg" then (r._value / 1000000.0) else r._value,
    _time: r._time
  }))

// Join data
join(tables: {loss: packetLoss, time: responseTime}, on: ["url"])
  |> map(fn: (r) => {
    age_sec = float(v: uint(v: now()) - uint(v: r._time_loss)) / 1000000000.0
    isOnline = if exists r.response_ms and r._value_loss < 50.0 and age_sec < 120.0 then true else false
    
    return {
      Building: getBuilding(ip: r.url),
      PhoneIP: r.url,
      PhoneName: getPhoneName(ip: r.url),
      PacketLoss: r._value_loss,
      ResponseTime: if exists r.response_ms then r.response_ms else 0.0,
      Status: if isOnline then "Online" else "Offline",
      StatusCode: if isOnline then 0.0 else 2.0,
      LastUpdate: age_sec
    }
  })
  |> sort(columns: ["Building", "PhoneIP"])
```

---

## Query 3: Phone Response Time Over Time (Graph)

Shows response time trends for phones grouped by building.

```flux
from(bucket: "telegraf")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    (r._field == "average_response_ms" or r._field == "rtt_avg")
  )
  |> map(fn: (r) => ({
    r with
    _value: if r._field == "rtt_avg" then (r._value / 1000000.0) else r._value,
    Building: if strings.hasPrefix(v: r.url, prefix: "10.30.1.") then "Hobble (A)"
      else if strings.hasPrefix(v: r.url, prefix: "10.30.2.") then "Hobble (B)"
      else if strings.hasPrefix(v: r.url, prefix: "10.30.3.") then "Student Union"
      else if strings.hasPrefix(v: r.url, prefix: "10.30.5.") then "Cosmetology"
      else if strings.hasPrefix(v: r.url, prefix: "10.30.15.") or strings.hasPrefix(v: r.url, prefix: "10.30.16.") or strings.hasPrefix(v: r.url, prefix: "10.30.17.") then "Tech Building"
      else "Other"
  }))
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> group(columns: ["Building", "url"])
  |> mean(column: "_value")
  |> group(columns: ["Building"])
  |> mean(column: "_value")
  |> yield(name: "response_time")
```

---

## Query 4: Offline Phones Alert

Identifies phones that are currently offline (high packet loss or no recent data).

```flux
from(bucket: "telegraf")
  |> range(start: -10m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> map(fn: (r) => {
    age_sec = float(v: uint(v: now()) - uint(v: r._time)) / 1000000000.0
    isOffline = r._value >= 50.0 or age_sec > 600.0
    
    return {
      PhoneIP: r.url,
      PacketLoss: r._value,
      LastUpdateAge: age_sec,
      Status: if isOffline then "Offline" else "Online",
      StatusCode: if isOffline then 2.0 else 0.0
    }
  })
  |> filter(fn: (r) => r.Status == "Offline")
  |> sort(columns: ["LastUpdateAge"], desc: true)
```

---

## Query 5: Phone Status Summary (Stat Panel)

Shows total phones, online count, and offline count.

```flux
total = from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> group()
  |> count()

online = from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> filter(fn: (r) => r._value < 50.0)
  |> group()
  |> count()

offline = from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> filter(fn: (r) => r._value >= 50.0)
  |> group()
  |> count()

union(tables: [total, online, offline])
  |> map(fn: (r) => ({
    Metric: if r.__value == total then "Total"
      else if r.__value == online then "Online"
      else "Offline",
    Count: float(v: r._value)
  }))
```

---

## Grafana Panel Recommendations

### Panel 1: Phone Status by Building (Table)
- **Type**: Table
- **Query**: Query 1 (Phone Status Overview by Building)
- **Columns**: Building, Online, Offline
- **Options**: Enable column sorting, format Online/Offline as numbers

### Panel 2: Individual Phone Status (Table)
- **Type**: Table
- **Query**: Query 2 (Phone Status Table)
- **Columns**: Building, PhoneIP, PhoneName, PacketLoss, ResponseTime, Status
- **Options**: Color-code Status column (green=Online, red=Offline)

### Panel 3: Response Time Graph
- **Type**: Time series
- **Query**: Query 3 (Phone Response Time Over Time)
- **Y-axis**: Response time (ms)
- **Legend**: Show Building names
- **Options**: Stack by Building

### Panel 4: Offline Phones Alert
- **Type**: Table or Alert list
- **Query**: Query 4 (Offline Phones Alert)
- **Columns**: PhoneIP, PacketLoss, LastUpdateAge, Status
- **Options**: Highlight offline phones in red

### Panel 5: Summary Stats
- **Type**: Stat panels (3 panels)
- **Query**: Query 5 (Phone Status Summary)
- **Options**: Show as individual stat cards or use panel repeat

---

## Building IP Subnet Mappings

| Subnet | Building/Segment | Category |
|--------|-----------------|----------|
| 10.30.1.x | Hobble Building (Segment A) | Administrative |
| 10.30.2.x | Hobble Building (Segment B) | Administrative |
| 10.30.3.x | Student Union | Student Services |
| 10.30.4.x | Building D | Academic |
| 10.30.5.x | Cosmetology | Academic |
| 10.30.6.x | Building F | Academic |
| 10.30.7.x | Student Housing | Student Living |
| 10.30.15.x | Tech Building | Academic |
| 10.30.16.x | Tech Building | Academic |
| 10.30.17.x | Tech Building | Academic |
| 10.30.22.x | Allied Health | Academic |
| 10.50.2.x | Off-Campus / GED ALC | Remote |
| 10.80.1.x | Remote Site 1 | Remote |
| 10.80.16.x | Facilities / Maintenance | Support |
| 10.80.33.x | Remote Site 3 | Remote |

---

## Notes

1. **Packet Loss Threshold**: Phones are considered "offline" if packet loss >= 50% or if no data received in last 10 minutes
2. **Response Time**: Normal response times should be < 100ms for local network
3. **Data Collection**: Telegraf pings phones every 30 seconds with 1 packet per ping
4. **Tagging**: Phone pings are identified by filtering for ping data without the `monitoring_type` tag (building switches have `monitoring_type = "building_connectivity"`)
5. **Customization**: Adjust the `getPhoneName()` function to add full IP-to-name mappings from your phone list

---

## Troubleshooting EOF Errors

If you encounter `EOF` errors when querying, try:

1. **Check InfluxDB connectivity**: Verify InfluxDB is running and accessible
   ```bash
   curl http://10.0.0.22:8086/health
   ```

2. **Simplify the query**: Start with a basic query to verify data exists
   ```flux
   from(bucket: "telegraf")
     |> range(start: -5m)
     |> filter(fn: (r) => r._measurement == "ping")
     |> limit(n: 10)
   ```

3. **Reduce time range**: If querying large time ranges, start with `-5m` or `-1h`

4. **Check for syntax errors**: Ensure all imports are present (`import "strings"`)

5. **Alternative: Filter by IP patterns instead of tags** (see alternative queries below)

---

## Alternative Approach: Filter by IP Address Patterns

If the tag-based filtering causes issues, you can filter phone pings by their IP address patterns directly:

```flux
import "strings"

from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    r._field == "percent_packet_loss" and
    (
      strings.hasPrefix(v: r.url, prefix: "10.30.1.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.2.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.3.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.4.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.5.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.6.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.7.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.10.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.13.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.15.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.16.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.17.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.19.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.22.") or
      strings.hasPrefix(v: r.url, prefix: "10.30.75.") or
      strings.hasPrefix(v: r.url, prefix: "10.40.4.") or
      strings.hasPrefix(v: r.url, prefix: "10.50.2.") or
      strings.hasPrefix(v: r.url, prefix: "10.70.1.") or
      strings.hasPrefix(v: r.url, prefix: "10.70.2.") or
      strings.hasPrefix(v: r.url, prefix: "10.70.73.") or
      strings.hasPrefix(v: r.url, prefix: "10.80.1.") or
      strings.hasPrefix(v: r.url, prefix: "10.80.16.") or
      strings.hasPrefix(v: r.url, prefix: "10.80.33.") or
      strings.hasPrefix(v: r.url, prefix: "172.20.1.") or
      strings.hasPrefix(v: r.url, prefix: "192.168.0.")
    )
  )
  |> group(columns: ["url"])
  |> last()
```

---

## Quick Start: Simplified Ready-to-Use Query

Here's a simplified query you can copy directly into Grafana for a basic phone status table:

```flux
from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> map(fn: (r) => {
    age_sec = float(v: uint(v: now()) - uint(v: r._time)) / 1000000000.0
    isOnline = r._value < 50.0 and age_sec < 180.0
    
    return {
      PhoneIP: r.url,
      PacketLoss: r._value,
      Status: if isOnline then "Online" else "Offline",
      StatusCode: if isOnline then 0.0 else 2.0,
      LastUpdate: age_sec
    }
  })
  |> sort(columns: ["PhoneIP"])
```

**Grafana Panel Setup:**
- **Panel Type**: Table
- **Query**: Copy the query above
- **Columns**: PhoneIP, PacketLoss, Status, LastUpdate
- **Value Mappings**: 
  - Status "Online" → green text
  - Status "Offline" → red text
- **Thresholds**: 
  - StatusCode = 0 → green
  - StatusCode = 2 → red

---

## Quick Reference: Phone Count by Building

Simple query showing phone counts grouped by building subnet:

```flux
import "strings"

from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "ping" and
    not exists r.monitoring_type and
    r._field == "percent_packet_loss"
  )
  |> group(columns: ["url"])
  |> last()
  |> map(fn: (r) => {
    ipParts = strings.split(v: r.url, t: ".")
    subnet = strings.joinStr(arr: [ipParts[0], ipParts[1], ipParts[2]], v: ".")
    
    building = if subnet == "10.30.1" then "Hobble (A)"
      else if subnet == "10.30.2" then "Hobble (B)"
      else if subnet == "10.30.3" then "Student Union"
      else if subnet == "10.30.5" then "Cosmetology"
      else if subnet == "10.30.15" or subnet == "10.30.16" or subnet == "10.30.17" then "Tech Building"
      else if subnet == "10.30.22" then "Allied Health"
      else subnet
    
    isOnline = if r._value < 50.0 then 1.0 else 0.0
    
    return {
      Building: building,
      Online: isOnline,
      Total: 1.0
    }
  })
  |> group(columns: ["Building"])
  |> reduce(
    identity: { Building: "", Total: 0.0, Online: 0.0 },
    fn: (r, accumulator) => ({
      Building: r.Building,
      Total: accumulator.Total + r.Total,
      Online: accumulator.Online + r.Online
    })
  )
  |> map(fn: (r) => ({
    Building: r.Building,
    Total: r.Total,
    Online: r.Online,
    Offline: r.Total - r.Online,
    OnlinePercent: (r.Online / r.Total) * 100.0
  }))
  |> sort(columns: ["Building"])
```

**Grafana Panel Setup:**
- **Panel Type**: Table
- **Query**: Copy the query above
- **Columns**: Building, Total, Online, Offline, OnlinePercent
- **Thresholds for OnlinePercent**:
  - 90-100% → green
  - 50-89% → yellow
  - 0-49% → red

