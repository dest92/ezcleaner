# Dot-source this script to put Blood and LLVM on PATH for the current session only.
# Usage: . .\scripts\env.ps1

$ErrorActionPreference = 'Stop'

if (-not $env:LOCALAPPDATA) {
    throw 'LOCALAPPDATA is not set; cannot locate Blood and LLVM.'
}

$toolDirs = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Blood\bin'),
    (Join-Path $env:LOCALAPPDATA 'Programs\LLVM\bin')
)

$missingDirs = @()
foreach ($dir in $toolDirs) {
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        $missingDirs += $dir
    }
}
if ($missingDirs.Count -gt 0) {
    throw "Missing tool directory: $($missingDirs -join ', '). Install Blood and LLVM under LOCALAPPDATA\Programs."
}

$current = @($env:PATH -split ';' | Where-Object { $_ -ne '' })
$add = @()
foreach ($dir in $toolDirs) {
    $present = $current | Where-Object { $_.TrimEnd('\') -ieq $dir.TrimEnd('\') }
    if (-not $present) {
        $add += $dir
    }
}
if ($add.Count -gt 0) {
    $env:PATH = (($add + $current) -join ';')
}

$required = @('blood', 'clang', 'lld-link', 'python', 'just')
$missingTools = @()
foreach ($tool in $required) {
    if (-not (Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue)) {
        $missingTools += $tool
    }
}
if ($missingTools.Count -gt 0) {
    throw "Missing required tool(s) on PATH: $($missingTools -join ', ')."
}
