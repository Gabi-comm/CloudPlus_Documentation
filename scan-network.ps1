# scan-network.ps1 — read-only check of the classroom lab network.
# Run in PowerShell:  powershell -ExecutionPolicy Bypass -File .\scan-network.ps1
# Nothing is changed; it only reports.

$ErrorActionPreference = 'SilentlyContinue'
function Head($t){ Write-Host "`n=== $t ===" -ForegroundColor Cyan }

Head "Adapters (Up)"
Get-NetAdapter | Where-Object Status -eq 'Up' |
  Format-Table Name,InterfaceDescription,LinkSpeed -Auto

Head "IPv4 addresses (TUNAY / WIFI)"
Get-NetIPAddress -AddressFamily IPv4 |
  Where-Object InterfaceAlias -in 'TUNAY','WIFI' |
  Format-Table InterfaceAlias,IPAddress,PrefixLength -Auto

Head "DNS servers"
Get-DnsClientServerAddress -AddressFamily IPv4 |
  Where-Object InterfaceAlias -in 'TUNAY','WIFI' |
  Format-Table InterfaceAlias,ServerAddresses -Auto

Head "Internet + DNS resolution"
"8.8.8.8 reachable : " + (Test-Connection 8.8.8.8 -Count 2 -Quiet)
$g = Resolve-DnsName github.com -Type A | Select-Object -First 1
"github.com -> " + $g.IPAddress

Head "Classroom LAN (Tunay na LAN)"
"router 10.12.1.4 : " + (Test-Connection 10.12.1.4 -Count 2 -Quiet)

Head "Lab VMs on the 10.x LAN (ping 10.<m>.1.50)"
foreach ($m in 1..20) {
  $ip = "10.$m.1.50"
  if (Test-Connection $ip -Count 1 -Quiet) { "  UP   $ip (PC $m)" }
}
"  (no line above = none answered; that's normal before VMs boot)"

Head "VMware services + bridge target"
Get-Service vmnetbridge,VMnetDHCP,'VMware NAT Service' | Format-Table Name,Status -Auto
$vmnet0 = Get-ChildItem 'HKLM:\SOFTWARE\WOW6432Node\VMware, Inc.\VMnetLib\VMnetConfig' |
  Where-Object PSChildName -eq 'vmnet0' | ForEach-Object { Get-ItemProperty $_.PSPath }
"VMnet0 DisplayName: " + $vmnet0.DisplayName + "  (pin 'Bridged to' = TUNAY / I219-LM in Virtual Network Editor)"

Head "Windows Firewall"
Get-NetFirewallProfile | Format-Table Name,Enabled,DefaultInboundAction -Auto

Head "Active port-forwards (phones -> VMs)"
netsh interface portproxy show all

Write-Host "`nScan done." -ForegroundColor Green
