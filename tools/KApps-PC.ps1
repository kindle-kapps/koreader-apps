# Windows companion. Uses the user's existing OpenSSH configuration.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet("Dashboard","Send","Receive")][string]$Mode,
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9.-]*$')][string]$Kindle,
    [string]$Key = (Join-Path $HOME ".ssh\kindle_ed25519"),
    [ValidateRange(1,65535)][int]$Port = 2222,
    [ValidateRange(10,3600)][int]$Interval = 30,
    [string]$Status = "",
    [switch]$Once
)
$ErrorActionPreference = "Stop"
$sshOptions = @("-o","BatchMode=yes","-o","StrictHostKeyChecking=yes","-o","ConnectTimeout=10","-i",$Key,"-p",$Port,"root@$Kindle")
$folder = "/mnt/us/koreader/settings"
function Send-KAppsData([string]$Name,[string]$Text) {
    $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
    if ($bytes.Length -eq 0 -or $bytes.Length -gt 32768) { throw "Use 1 to 32768 UTF-8 bytes." }
    $target = "$folder/$Name"
    [Convert]::ToBase64String($bytes) | ssh @sshOptions "umask 077; tr -d '\r\n' | base64 -d > $target.part && test `$(wc -c < $target.part) -eq $($bytes.Length) && mv $target.part $target"
    if ($LASTEXITCODE -ne 0) { throw "SSH upload failed." }
}
if ($Mode -eq "Send") {
    Send-KAppsData "kapps-in.txt" (Get-Clipboard -Raw)
    return
}
if ($Mode -eq "Receive") {
    $encoded = ssh @sshOptions "cd $folder && test -f kapps-out.txt && base64 kapps-out.txt"
    if ($LASTEXITCODE -ne 0) { throw "No outgoing text or SSH unavailable." }
    $bytes = [Convert]::FromBase64String(($encoded -join ""))
    Set-Clipboard -Value ([Text.Encoding]::UTF8.GetString($bytes))
    # Only acknowledge the exact payload we received.
    $digest = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace("-","").ToLowerInvariant()
    ssh @sshOptions "cd $folder && sha256sum kapps-out.txt | grep -q '^$digest ' && rm kapps-out.txt"
    if ($LASTEXITCODE -ne 0) { Write-Warning "Clear exchange files on the reader if necessary." }
    return
}
do {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'"
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $data = @{
        at = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        cpu = [int]$cpu.PercentProcessorTime
        ram = [int](100 * (1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))
        disk = [int](100 * (1 - $disk.FreeSpace / $disk.Size))
        uptime = [int]((Get-Date) - $os.LastBootUpTime).TotalMinutes
        processes = [int]$os.NumberOfProcesses
        interval = $Interval
        status = $Status
    }
    Send-KAppsData "kapps-dashboard.json" ($data | ConvertTo-Json -Compress)
    if (!$Once) { Start-Sleep -Seconds $Interval }
} until ($Once)
