# Verifying a wireless RADIUS migration

Use this procedure when a Windows enterprise Wi-Fi network uses Aruba controllers and ClearPass, and the target RADIUS servers have new certificates. Record environment-specific evidence in the internal change record.

## Trace the active path

1. On each managed controller, follow the production virtual AP to its AAA profile and 802.1X server group. Record the server order, load balancing, and fail-through settings. Check the accounting group and the configured sources for Change of Authorization as well.
2. In ClearPass Access Tracker, filter by the client adapter MAC, SSID, and local time. Record the processing node, EAP method, identity type, and result. Match a successful connection to an Access-Accept on the intended node.
3. On a failing Windows PC, inspect the full messages in the WLAN-AutoConfig Operational log and the effective wireless profile. A user certificate expiration, a client alert about the server's issuing CA, and an incomplete EAP transaction warrant different follow-up. A timeout alone does not identify the cause.

## Verify certificates and the managed client profile

1. On each target node, check the RADIUS/EAP certificate selected for the matched service, including any service-specific override. Record the name, issuer, chain, and expiration. The administrator web portal can use a separate certificate.
2. Compare the expected RADIUS names and trusted issuing roots in the managed Wi-Fi profile with every target node. Keep server validation enabled. For EAP-TLS, separately verify the selected client certificate, its validity, and its renewal path.
3. Pilot the intended profile on an affected managed PC. Use an isolated test SSID or server group to exercise each node independently. Record an Access-Accept on each, check that no unexpected trust prompt appears, and test pre-logon machine authentication if the deployment requires it. Use the production SSID for a final pilot before wider deployment.

## Determine when the old service can retire

1. Inventory wireless, wired, VPN, and administrative RADIUS clients that reference the old nodes or virtual IP. Include accounting and Change of Authorization. Correlate recent server logs with each client owner. Controller counters sampled twice can confirm activity, but aggregate counters alone cannot attribute it to an SSID.
2. Check target licensing, support status, identity-source connectivity, and authentication behavior during a WAN outage against the site's requirements.
3. Migrate each verified dependency through an approved change. Verify sign-in, accounting, authorization changes where used, and failover. Keep the prior settings available for rollback. Retire the old service after its consumers have moved and monitoring over a representative operating cycle confirms the result.
