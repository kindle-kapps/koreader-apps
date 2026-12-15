# Windows companion. Uses the user's existing OpenSSH configuration.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet("Dashboard","Send","Receive","Remote")][string]$Mode,
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9.-]*$')][string]$Kindle,
    [string]$Key = (Join-Path $HOME ".ssh\kindle_ed25519"),
    [ValidateRange(1,65535)][int]$Port = 2222,
    [ValidateRange(10,3600)][int]$Interval = 30,
    [string]$Status = "",
    [switch]$Once,
    [switch]$DryRun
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
if ($Mode -eq "Remote") {
    # Only local, fixed virtual-key combinations. Never evaluate text from the reader.
    $keys = @{
        play=@(179); prev=@(177); next=@(176); down=@(174); up=@(175); mute=@(173)
        start=@(116); back=@(33); forward=@(34); blank=@(66); endshow=@(27)
        switch=@(18,9); left=@(91,37); right=@(91,39); desktop=@(91,68)
    }
    if (!$DryRun -and -not ("KAppsKeys" -as [type])) {
        Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class KAppsKeys {
    [DllImport("user32.dll")]
    private static extern void keybd_event(byte key, byte scan, uint flags, System.UIntPtr extra);
    public static void Press(byte[] keys) {
        foreach (byte k in keys) keybd_event(k, 0, 0, System.UIntPtr.Zero);
        for (int i=keys.Length-1; i>=0; --i) keybd_event(keys[i], 0, 2, System.UIntPtr.Zero);
    }
}
'@
    }
    $token = [Guid]::NewGuid().ToString("N")
    $loop = @'
cd /mnt/us/koreader/settings || exit 1
umask 077
token=TOKEN
session=kapps-remote.session
printf %s "$token" > "$session.$token" && mv "$session.$token" "$session" || exit 1
trap 'if [ "$(cat "$session")" = "$token" ]; then rm -f "$session"; fi' EXIT
round=0
while [ "$(cat "$session")" = "$token" ]; do
    if [ $((round % 15)) = 0 ]; then
        echo ping || exit 1
        touch "$session"
    fi
    round=$((round + 1))
    if [ ONCE = 1 ] && [ "$round" -gt 200 ]; then exit 2; fi
    for file in kapps-remote-"$token"-*; do
        [ -f "$file" ] || break
        action=$(head -c 16 "$file")
        rm -f "$file" || exit 1
        printf '%s\n' "$action" || exit 1
        if [ ONCE = 1 ]; then exit 0; fi
    done
    usleep 200000 2>/dev/null || sleep 1
done
'@
    Write-Host "K-Remote - Ctrl+C to stop"
    $command = $loop.Replace("TOKEN",$token).Replace("ONCE",[string][int]$Once.IsPresent).Replace("`r","")
    $command | ssh @sshOptions "tr -d '\r' | sh -s" | ForEach-Object {
        if ($keys.ContainsKey($_)) {
            if ($DryRun) { Write-Output $_ }
            else { [KAppsKeys]::Press($keys[$_]) }
        }
    }
    if ($LASTEXITCODE -ne 0) { throw "Remote session ended." }
    return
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
