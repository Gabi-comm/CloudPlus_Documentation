# wifi-test.ps1 — can devices on this Wi-Fi reach each other?
# Run on the instructor laptop, then open the address it prints on a phone (same Wi-Fi).
# If the phone shows "Wi-Fi OK", the Wi-Fi allows device-to-device traffic and the
# phone part of the lab will work. Press Ctrl+C to stop. Changes nothing.
#
#   powershell -ExecutionPolicy Bypass -File .\wifi-test.ps1

param([int]$Port = 8099)

$ip = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias 'WIFI','Wi-Fi' -ErrorAction SilentlyContinue |
       Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress
$l = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Any, $Port)
$l.Start()
Write-Host "On a phone (same Wi-Fi) open:  http://${ip}:$Port" -ForegroundColor Cyan
Write-Host "Waiting... (Ctrl+C to stop)"
try {
  while ($true) {
    $c = $l.AcceptTcpClient()
    $s = $c.GetStream()
    Start-Sleep -Milliseconds 200          # let the browser finish sending its request
    $body = 'Wi-Fi OK: this device reached the instructor laptop.'
    $r = [Text.Encoding]::UTF8.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n$body")
    $s.Write($r, 0, $r.Length)
    Write-Host ("  reached by " + $c.Client.RemoteEndPoint.Address) -ForegroundColor Green
    $c.Close()
  }
} finally { $l.Stop() }
