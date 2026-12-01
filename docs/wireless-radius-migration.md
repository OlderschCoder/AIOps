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

### When a managed PC has no saved profile

Run `netsh wlan show profile name="<SSID>"` on one affected PC. If the profile is missing, Windows can ask for an enterprise username and password when the user picks the network manually. Use the affected user's domain sign-in. A new server trust prompt requires verifying the RADIUS identity before entering credentials.

The [Windows PEAP pilot profile template](windows-peap-pilot.xml.in) uses the Windows logon credentials with PEAP/MSCHAPv2 and validates the RADIUS certificate. Create an XML copy for the pilot. Set both SSID names, the SSID's hexadecimal byte value, the certificate's RADIUS DNS name and the issuing root's space-separated SHA-1 thumbprint. Verify that the root is trusted on the PC. Copy the completed XML to the test PC, then run `netsh wlan add profile filename="<path-to-XML>" user=all` from an elevated terminal. Connect as the affected user and match the result to its Access Tracker entry. Test pre-logon if the profile is for a shared PC.

## Replace a subscriber's RADIUS certificate

1. Record the selected node, certificate usage, leaf thumbprint, and current RADIUS service state. Confirm the primary can serve requests while the subscriber is being updated.
2. Export the subscriber's current RADIUS certificate and key as an encrypted PKCS#12 rollback package. Verify it opens and contains the expected leaf and private key. Keep the encrypted package and recovery material in approved protected storage.
3. Verify the replacement leaf thumbprint, DNS names, issuing chain, expiration, and private key. When reusing a certificate assigned to HTTPS, verify the exact leaf independently. A certificate for the organization's base domain may omit the RADIUS names.
4. In the Certificate Store, select the subscriber and **RADIUS/EAP Server Certificate** in the import dialog. Import the encrypted replacement and record the success event, time, and active issuer on the subscriber.
5. Check RADIUS service status on the subscriber and the primary. Correlate a new client authentication with its processing node and SSID in Access Tracker. Record separately whether the installation succeeded and whether a client authenticated through the updated node. For a change-related failure, restore the validated rollback package to the same node and usage and repeat verification.

[ClearPass 6.9 server certificate import procedure](https://arubanetworking.hpe.com/techdocs/ClearPass/6.9/PolicyManager/Content/CPPM_UserGuide/Admin/ServerCertificate_Import_Server_Certificate.htm)

## Determine when the old service can retire

1. Inventory wireless, wired, VPN, and administrative RADIUS clients that reference the old nodes or virtual IP. Include accounting and Change of Authorization. Correlate recent server logs with each client owner. Controller counters sampled twice can confirm activity, but aggregate counters alone cannot attribute it to an SSID.
2. Check target licensing, support status, identity-source connectivity, and authentication behavior during a WAN outage against the site's requirements.
3. Migrate each verified dependency through an approved change. Verify sign-in, accounting, authorization changes where used, and failover. Keep the prior settings available for rollback. Retire the old service after its consumers have moved and monitoring over a representative operating cycle confirms the result.
