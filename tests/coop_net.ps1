param([switch]$Render, [switch]$Lag, [string]$godot = 'C:\Users\Korne\Desktop\Godot v4.6.2.exe', [string]$Pack,
    [switch]$Combat, [switch]$Vulkan, [switch]$MathFirst, [switch]$Weapons, [switch]$Native)
$ErrorActionPreference = 'Stop'
if ($Native -and (!$Combat -or !$Pack)) { throw '-Native requires -Combat and -Pack <exe>' }
if ($Vulkan -and $Render) { throw 'Choose either -Render or -Vulkan' }
$testRoot = "$env:TEMP\opencode\jonny-net-test"
$common = @('--headless','--max-fps','100','--script','res://tests/coop_net.gd','--quit-after','4200','--')
if ($Combat) {
    $common[4] = 'res://tests/coop_combat.gd'
    $common[6] = '12000'
    if ($Native) {
        # Windows release templates ignore --script. Only the private test copy
        # gets a main-loop override. Never write into the original EXE directory.
        $nativeDir = Join-Path $testRoot ([guid]::NewGuid().ToString())
        New-Item -ItemType Directory -Force $nativeDir | Out-Null
        $godot = Join-Path $nativeDir 'combat.exe'
        Copy-Item -LiteralPath $Pack -Destination $godot
        Set-Content "$nativeDir\override.cfg" "[application]`nrun/main_loop_type=`"CoopCombatTest`""
        $common = $common[0,1,2,5,6,7]
    }
    if ($MathFirst) { $common += '--math-first' }
    if ($Weapons) { $common += '--weapons' }
}
if (!$Pack) { $common += '--coop' }
if ($Lag) { $common += '--link-test' }
if ($Render) { $common = @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--windowed','--resolution','800x450') + $common[1..($common.Length-1)] }
if ($Vulkan) { $common = @('--rendering-method','mobile','--rendering-driver','vulkan','--windowed','--resolution','1280x720') + $common[1..($common.Length-1)] }
if ($Pack -and !$Native) { $common = @('--main-pack', ('"{0}"' -f (Resolve-Path $Pack).Path)) + $common }
$previous = $env:APPDATA
try {
    $running = foreach ($role in @('host', 'guest')) {
        $env:APPDATA = "$testRoot\$role"
        New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
        $options = if ($role -eq 'host') { $common + '--server-test' } else { $common }
        if ($Native) {
            $options = @('--log-file', ('"{0}"' -f "$testRoot\$role.log")) + $options
            Start-Process $godot -WorkingDirectory $nativeDir -ArgumentList $options -PassThru
        } else {
            Start-Process $godot -ArgumentList $options -RedirectStandardOutput "$testRoot\$role.log" -RedirectStandardError "$testRoot\$role.err" -PassThru
        }
    }
    $failed = $false
    foreach ($process in $running) {
        if (!$process.WaitForExit($(if ($Combat) { 120000 } else { 45000 }))) { $process.Kill(); $failed = $true }
        if ($process.ExitCode -ne 0) { Write-Output "Process $($process.Id): exit $($process.ExitCode)"; $failed = $true }
    }
    foreach ($role in @('host','guest')) {
        $errors = if ($Native) { "$testRoot\$role.log" } else { "$testRoot\$role.err" }
        Get-Content $errors | Select-String 'SCRIPT ERROR|ERROR:|at: .*gd:' | Select-Object -First 18
        Get-Content "$testRoot\$role.log" | Select-String 'NET '
        if (!(Select-String -Quiet -Path "$testRoot\$role.log" -Pattern 'NET .*failures: 0') -or
            (Select-String -Quiet -Path $errors -Pattern 'SCRIPT ERROR|FAIL:')) { $failed = $true }
    }
    if ($failed) { exit 1 }
} finally {
    $env:APPDATA = $previous
    if ($Native) { Remove-Item -LiteralPath $nativeDir -Force -Recurse }
}
