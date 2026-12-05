# find-lab-vms.ps1 — find the students' lab VMs on the Wi-Fi (read-only).
# Each student PC forwards ports 8080 (phone remote) and 3000 (Grafana) to its VM
# with VMware NAT port forwarding, so the VMs answer at the PCs' Wi-Fi addresses.
#
#   powershell -ExecutionPolicy Bypass -File .\find-lab-vms.ps1
#   powershell -ExecutionPolicy Bypass -File .\find-lab-vms.ps1 -Subnet 192.168.1
#
# It only checks whether ports answer; it changes nothing.

param(
  [string]$Subnet = "",          # first three numbers, e.g. 192.168.1 (default: this laptop's Wi-Fi)
  [int[]]$Ports = @(8080, 3000, 80),
  [int]$TimeoutMs = 400
)

if (-not $Subnet) {
  $wifi = Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias 'WIFI','Wi-Fi' -ErrorAction SilentlyContinue |
          Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1
  if (-not $wifi) { Write-Host "No Wi-Fi address found. Use -Subnet 192.168.1" -ForegroundColor Red; exit 1 }
  $Subnet = ($wifi.IPAddress -split '\.')[0..2] -join '.'
  $me = $wifi.IPAddress
}
Write-Host "Scanning $Subnet.1-254 for ports $($Ports -join ', ') ..." -ForegroundColor Cyan

# Start every connection at once, then wait once: about one timeout for the whole subnet.
$jobs = foreach ($h in 1..254) {
  foreach ($p in $Ports) {
    $c = New-Object System.Net.Sockets.TcpClient
    [pscustomobject]@{ Ip = "$Subnet.$h"; Port = $p; Client = $c; Task = $c.ConnectAsync("$Subnet.$h", $p) }
  }
}
Start-Sleep -Milliseconds $TimeoutMs
$open = foreach ($j in $jobs) {
  if ($j.Task.IsCompleted -and -not $j.Task.IsFaulted -and $j.Client.Connected) { $j }
  $j.Client.Close()
}

$byIp = $open | Group-Object Ip
if (-not $byIp) {
  Write-Host "Nothing answered. VMs off, port forwarding not set, a firewall, or the Wi-Fi blocks devices from each other." -ForegroundColor Yellow
  exit 0
}

$rows = foreach ($g in ($byIp | Sort-Object { [int](($_.Name -split '\.')[3]) })) {
  $ports = $g.Group.Port
  $name = try { [System.Net.Dns]::GetHostEntry($g.Name).HostName } catch { "" }
  [pscustomobject]@{
    PC       = $name
    WiFiIP   = $g.Name + $(if ($g.Name -eq $me) { "  (this laptop)" } else { "" })
    Phone    = if ($ports -contains 8080) { "http://$($g.Name):8080" } else { "-" }
    Grafana  = if ($ports -contains 3000) { "http://$($g.Name):3000" } else { "-" }
    Console  = if ($ports -contains 80)   { "http://$($g.Name)" }      else { "-" }
  }
}
$rows | Format-Table -AutoSize
Write-Host "$(@($rows | Where-Object Phone -ne '-').Count) VM(s) with the phone remote, $(@($rows | Where-Object Grafana -ne '-').Count) with Grafana." -ForegroundColor Green
