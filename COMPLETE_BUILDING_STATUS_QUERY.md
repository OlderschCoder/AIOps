# Complete Building Status Query - Improved

## Updated Query with Better Building Name Mapping

```flux
import "strings"

from(bucket: "telegraf")
  |> range(start: -5m)
  |> filter(fn: (r) =>
    r._measurement == "snmp" and
    r._field == "sysUpTime"
  )
  |> group(columns: ["source", "sysName"])
  |> last()
  |> map(fn: (r) => {
    age_sec = float(v: uint(v: now()) - uint(v: r._time)) / 1000000000.0
    uptime_days = float(v: r._value) / 8640000.0
    
    sysNameLower = strings.toLower(v: string(v: r.sysName))
    sysNameUpper = strings.toUpper(v: string(v: r.sysName))
    
    // Core Infrastructure - Hobble AA-158
    building = if r.source == "192.168.1.1" then "FortiGate Firewall (Hobble AA-158)"
      else if r.source == "192.168.2.70" then "Nexus Core 1 (Hobble AA-158)"
      else if r.source == "192.168.2.71" then "Nexus Core 2 (Hobble AA-158)"
      // Core Infrastructure - Hobble AA-144
      else if r.source == "192.168.2.1" then "Hobble Core Access (AA-144)"
      else if r.source == "10.80.33.1" then "Hobble Core SVI (AA-144)"
      else if r.source == "192.168.2.40" then "Hobble 6100 Access (AA-144)"
      // Core Infrastructure - Tech Building
      else if r.source == "192.168.2.72" then "Tech Core 3"
      else if r.source == "192.168.2.73" then "Tech Core 4"
      // Hobble Building
      else if r.source == "192.168.2.199" then "Hobble HR AA105"
      else if r.source == "192.168.2.201" then "Hobble A144-1"
      else if r.source == "192.168.2.202" then "Hobble A144-2"
      else if r.source == "10.70.34.1" then "Hobble AA105 SVI"
      // Academic Buildings
      else if r.source == "192.168.2.196" then "B Building (Boiler Room)"
      else if r.source == "192.168.2.171" then "Cosmetology"
      else if r.source == "192.168.2.190" then "Tech T122 (mgmt)"
      else if r.source == "10.30.16.1" then "Tech T122 (SVI)"
      else if r.source == "192.168.2.186" then "Tech B141"
      else if r.source == "192.168.2.187" then "Tech D201"
      else if r.source == "192.168.2.188" then "Tech TT103"
      else if r.source == "192.168.2.189" then "Tech TA107"
      else if r.source == "10.70.89.1" then "Humanities H128"
      else if r.source == "192.168.2.203" then "Sharp Center"
      else if r.source == "192.168.2.195" then "Agriculture V201"
      // Student Living
      else if r.source == "192.168.2.175" then "Student Living Center (SLC151)"
      else if r.source == "192.168.2.179" then "SLG Switch G"
      else if r.source == "192.168.2.181" then "Tech Dorms J (SLJ)"
      else if r.source == "192.168.2.182" then "Tech Dorm SLR"
      else if r.source == "192.168.2.183" then "Student Living SLS"
      else if r.source == "192.168.2.184" then "Student Living SLT"
      else if r.source == "192.168.2.212" then "Student Health Center"
      // Other Buildings
      else if r.source == "192.168.2.200" then "Student Union"
      else if r.source == "192.168.2.204" then "Softball Field"
      else if r.source == "192.168.2.205" then "Maintenance"
      // Pattern: Health Center switches
      else if sysNameLower =~ /healthcenter|health-center|health_center/ then "Student Health Center"
      // Pattern: Switches with -A or -AA are Hobble server room connections
      else if r.sysName =~ /-A[0-9]/ or r.sysName =~ /-AA[0-9]/ then "Hobble Building (Server Room)"
      // Pattern: Tech building switches
      else if r.sysName =~ /-T[0-9]/ or r.sysName =~ /-TA[0-9]/ or r.sysName =~ /-TB[0-9]/ or r.sysName =~ /-TD[0-9]/ or r.sysName =~ /-TT[0-9]/ then "Tech Building " + sysNameUpper
      // Pattern: Humanities
      else if sysNameLower =~ /h128|humanities/ then "Humanities"
      // Pattern: Sharp Center
      else if sysNameLower =~ /scc|sharp/ then "Sharp Center"
      // Pattern: Agriculture
      else if sysNameLower =~ /v201|agriculture/ then "Agriculture V201"
      // Default: use sysName
      else string(v: r.sysName)
    
    // Category mapping
    building_category = if building =~ /FortiGate|Nexus Core|Core|Hobble Core|Tech Core/ then "Infrastructure"
      else if building =~ /Hobble|AA-144|AA-158|AA105|A144/ then "Administrative"
      else if building =~ /Tech Building|Tech T122|Tech B141|Tech D201|Tech TT103|Tech TA107|B Building|Cosmetology|Humanities|Creative Arts|Sharp|Epworth|Agriculture/ then "Academic"
      else if building =~ /Student Living|SLG|SLJ|SLR|SLS|SLT|SLC|Student Union|Student Health/ then "Student Living"
      else "Other"
    
    return {
      Category: building_category,
      Building: building,
      SwitchIP: r.source,
      SwitchName: string(v: r.sysName),
      UptimeDays: uptime_days,
      Status: if age_sec > 300.0 then "Offline"
        else if age_sec > 120.0 then "Warning"
        else "Online",
      StatusCode: if age_sec > 300.0 then 2.0
        else if age_sec > 120.0 then 1.0
        else 0.0,
      LastUpdateAge: age_sec
    }
  })
  |> keep(columns: ["Category", "Building", "SwitchIP", "SwitchName", "UptimeDays", "Status", "StatusCode", "LastUpdateAge"])
  |> group(columns: [])
  |> sort(columns: ["Category", "Building"])
```

## Complete Building Mappings

### Infrastructure (Hobble AA-158 & AA-144)
- **FortiGate Firewall**: 192.168.1.1 (Hobble AA-158)
- **Nexus Core 1**: 192.168.2.70 (Hobble AA-158)
- **Nexus Core 2**: 192.168.2.71 (Hobble AA-158)
- **Hobble Core Access**: 192.168.2.1 (AA-144)
- **Hobble Core SVI**: 10.80.33.1 (AA-144)
- **Hobble 6100 Access**: 192.168.2.40 (AA-144)
- **Tech Core 3**: 192.168.2.72
- **Tech Core 4**: 192.168.2.73

### Administrative (Hobble Building)
- **Hobble HR AA105**: 192.168.2.199
- **Hobble AA105 SVI**: 10.70.34.1
- **Hobble A144-1**: 192.168.2.201
- **Hobble A144-2**: 192.168.2.202
- **Hobble Building (Server Room)**: Pattern matching `-A[0-9]` or `-AA[0-9]`

### Academic Buildings
- **B Building (Boiler Room)**: 192.168.2.196
- **Cosmetology**: 192.168.2.171
- **Tech T122 (mgmt)**: 192.168.2.190
- **Tech T122 (SVI)**: 10.30.16.1
- **Tech B141**: 192.168.2.186
- **Tech D201**: 192.168.2.187
- **Tech TT103**: 192.168.2.188
- **Tech TA107**: 192.168.2.189
- **Humanities H128**: 10.70.89.1
- **Sharp Center**: 192.168.2.203
- **Agriculture V201**: 192.168.2.195
- **Tech Building switches**: Pattern matching `-T[0-9]`, `-TA[0-9]`, `-TB[0-9]`, `-TD[0-9]`, `-TT[0-9]`

### Student Living
- **Student Living Center (SLC151)**: 192.168.2.175
- **SLG Switch G**: 192.168.2.179
- **Tech Dorms J (SLJ)**: 192.168.2.181
- **Tech Dorm SLR**: 192.168.2.182
- **Student Living SLS**: 192.168.2.183
- **Student Living SLT**: 192.168.2.184
- **Student Health Center**: 192.168.2.212 (or pattern matching `healthcenter`, `health-center`, `health_center`)

### Other Buildings
- **Student Union**: 192.168.2.200
- **Softball Field**: 192.168.2.204
- **Maintenance**: 192.168.2.205

## Pattern Matching Rules

### Infrastructure
- **FortiGate**: Direct IP mapping (192.168.1.1)
- **Nexus Cores**: Direct IP mappings (192.168.2.70, 192.168.2.71, 192.168.2.72, 192.168.2.73)

### Hobble Building Switches
- **Pattern**: `-A[0-9]` or `-AA[0-9]` (e.g., `swa-a144`, `swa-aa105`)
- **Category**: Administrative
- **Description**: Server room to server room connections within Hobble building

### Tech Building Switches
- **Pattern**: `-T[0-9]`, `-TA[0-9]`, `-TB[0-9]`, `-TD[0-9]`, `-TT[0-9]` (e.g., `swa-t122`, `swa-ta107`, `swa-tb141`)
- **Category**: Academic
- **Description**: Tech/technical building switches

### Student Health Center
- **Pattern**: Contains `healthcenter`, `health-center`, or `health_center` (case-insensitive)
- **IP**: 192.168.2.212
- **Category**: Student Living

### Humanities
- **Pattern**: Contains `h128` or `humanities` (case-insensitive)
- **IP**: 10.70.89.1
- **Category**: Academic

### Sharp Center
- **Pattern**: Contains `scc` or `sharp` (case-insensitive)
- **IP**: 192.168.2.203
- **Category**: Academic

### Agriculture
- **Pattern**: Contains `v201` or `agriculture` (case-insensitive)
- **IP**: 192.168.2.195
- **Category**: Academic

## Expected Output Categories

### Infrastructure
- FortiGate Firewall (Hobble AA-158)
- Nexus Core 1 (Hobble AA-158)
- Nexus Core 2 (Hobble AA-158)
- Hobble Core Access (AA-144)
- Hobble Core SVI (AA-144)
- Hobble 6100 Access (AA-144)
- Tech Core 3
- Tech Core 4

### Administrative
- Hobble Building (Server Room) - switches with -A or -AA pattern
- Hobble A144-1
- Hobble A144-2
- Hobble HR AA105
- Hobble AA105 SVI

### Academic
- B Building (Boiler Room)
- Cosmetology
- Tech T122 (mgmt & SVI)
- Tech B141
- Tech D201
- Tech TT103
- Tech TA107
- Tech Building switches (pattern matched)
- Humanities H128
- Sharp Center
- Agriculture V201

### Student Living
- Student Living Center (SLC151)
- SLG Switch G
- Tech Dorms J (SLJ)
- Tech Dorm SLR
- Student Living SLS
- Student Living SLT
- Student Health Center

### Other
- Student Union
- Softball Field
- Maintenance
- Any unmapped switches

## Improvements Made

1. ✅ Added Infrastructure category for FortiGate and Nexus cores
2. ✅ Included all core switches in Hobble AA-158 and AA-144
3. ✅ Added comprehensive building IP mappings
4. ✅ Enhanced pattern matching for Humanities, Sharp Center, and Agriculture
5. ✅ Added all Tech building switches (T122, B141, D201, TT103, TA107)
6. ✅ Added Student Health Center mapping
7. ✅ Organized buildings by category (Infrastructure, Administrative, Academic, Student Living, Other)

This query now includes all monitored infrastructure and buildings!

