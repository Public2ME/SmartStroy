$ErrorActionPreference = 'Stop'

$sshTarget = '!Admin_ISG!@93.125.2.7'
$sshPort = 7722
$localPort = 15432
$databaseHost = '127.0.0.1'
$databasePort = 5432
$forwardSpec = '{0}:{1}:{2}' -f $localPort, $databaseHost, $databasePort

$ssh = Get-Command ssh.exe -ErrorAction Stop
$listeners = @(
  Get-NetTCPConnection -LocalPort $localPort -State Listen -ErrorAction SilentlyContinue
)

if ($listeners.Count -gt 0) {
  foreach ($processId in ($listeners.OwningProcess | Sort-Object -Unique)) {
    $process = Get-CimInstance Win32_Process -Filter "ProcessId = $processId" `
      -ErrorAction SilentlyContinue
    if ($process -and $process.Name -eq 'ssh.exe') {
      Write-Host "ssh.exe (PID $processId) is already listening on port $localPort; not starting another instance."
      Write-Host "If this is the database tunnel, connect to 127.0.0.1:$localPort."
      exit 0
    }
  }

  $owners = ($listeners.OwningProcess | Sort-Object -Unique) -join ', '
  Write-Error "Port $localPort is already in use (PID: $owners). Free the port or change localPort in this script."
  exit 1
}

Write-Host "Starting SSH tunnel to $sshTarget. Enter your SSH password if prompted."
Write-Host "Keep this window open; press Ctrl+C to stop the tunnel."

$arguments = @(
  '-N',
  '-L', $forwardSpec,
  '-p', "$sshPort",
  '-o', 'ExitOnForwardFailure=yes',
  '-o', 'ServerAliveInterval=30',
  '-o', 'ServerAliveCountMax=3',
  $sshTarget
)

& $ssh.Source @arguments
exit $LASTEXITCODE
