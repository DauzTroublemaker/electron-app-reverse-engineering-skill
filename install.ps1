<#
.SYNOPSIS
    Install the electron-app-reverse-engineering skill into Desktop and Terminal agents on Windows.
.EXAMPLE
    .\install.ps1 -Target all -DryRun
.EXAMPLE
    .\install.ps1 -Target claude,codex,opencode,hermes,cursor
.EXAMPLE
    .\install.ps1 -ProjectDir D:\path\to\project
#>
[CmdletBinding()]
param(
    [string[]]$Target = @("all"),
    [string]$ProjectDir = "",
    [switch]$DryRun,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$SkillName = "electron-app-reverse-engineering"
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceDir = Join-Path $RootDir $SkillName

if (-not (Test-Path (Join-Path $SourceDir "SKILL.md"))) {
    throw "Source skill not found at: $SourceDir"
}

function Resolve-RealPath {
    param([string]$PathToCheck)
    if (-not (Test-Path $PathToCheck)) { return $PathToCheck }
    $item = Get-Item $PathToCheck -Force
    if ($item.LinkType -and $item.Target) {
        $targetVal = $item.Target
        if ($targetVal -is [array]) { $targetVal = $targetVal[0] }
        return $targetVal
    }
    return $PathToCheck
}

function Get-AgentSkillsRoot {
    param([string]$AgentName)
    $homeDir = $env:USERPROFILE
    switch ($AgentName.ToLowerInvariant()) {
        "claude"         { return (Join-Path $homeDir ".claude\skills") }
        "codex"          { return (Join-Path $homeDir ".codex\skills") }
        "opencode"       { return (Join-Path $homeDir ".config\opencode\skills") }
        "cursor"         { return (Join-Path $homeDir ".cursor\skills") }
        "cline"          { return (Join-Path $homeDir ".cline\skills") }
        "zcode"          { return (Join-Path $homeDir ".zcode\skills") }
        "antigravity"    { return (Join-Path $homeDir ".agents\skills") }
        "agents"         { return (Join-Path $homeDir ".agents\skills") }
        "gemini-library" { return (Join-Path $homeDir ".gemini\skill-library") }
        "hermes" {
            $hLink = Join-Path $homeDir ".hermes\skills"
            if (Test-Path $hLink) { return (Resolve-RealPath $hLink) }
            $localHermes = Join-Path $env:LOCALAPPDATA "hermes\skills"
            if (Test-Path $localHermes) { return $localHermes }
            return $hLink
        }
        "openclaw" {
            $partA = Join-Path $homeDir ".openclaw\skills-a"
            if (Test-Path $partA) { return $partA }
            return (Join-Path $homeDir ".openclaw\skills")
        }
        default { throw "Unknown target agent: $AgentName" }
    }
}

function Test-AgentInstalled {
    param([string]$AgentName)
    $homeDir = $env:USERPROFILE
    switch ($AgentName.ToLowerInvariant()) {
        "claude"         { return (Test-Path (Join-Path $homeDir ".claude")) }
        "codex"          { return (Test-Path (Join-Path $homeDir ".codex")) }
        "opencode"       { return (Test-Path (Join-Path $homeDir ".config\opencode")) }
        "cursor"         { return (Test-Path (Join-Path $homeDir ".cursor")) }
        "cline"          { return (Test-Path (Join-Path $homeDir ".cline")) }
        "zcode"          { return (Test-Path (Join-Path $homeDir ".zcode")) }
        "antigravity"    { return (Test-Path (Join-Path $homeDir ".agents")) }
        "agents"         { return (Test-Path (Join-Path $homeDir ".agents")) }
        "gemini-library" { return (Test-Path (Join-Path $homeDir ".gemini\skill-library")) }
        "hermes"         { return ((Test-Path (Join-Path $homeDir ".hermes")) -or (Test-Path (Join-Path $env:LOCALAPPDATA "hermes"))) }
        "openclaw"       { return (Test-Path (Join-Path $homeDir ".openclaw")) }
        default          { return $false }
    }
}

$AllAgents = @("claude", "codex", "opencode", "hermes", "cursor", "cline", "zcode", "openclaw", "antigravity", "gemini-library")

$RequestedTargets = @()
foreach ($t in $Target) {
    foreach ($part in ($t -split ",")) {
        $trimmed = $part.Trim().ToLowerInvariant()
        if ($trimmed) { $RequestedTargets += $trimmed }
    }
}

$Destinations = @()

if ($ProjectDir) {
    $resolvedProj = (Resolve-Path $ProjectDir).Path
    $Destinations += @{ Label = "project:.agents"; Path = (Join-Path $resolvedProj (".agents\skills\" + $SkillName)) }
    $Destinations += @{ Label = "project:.claude"; Path = (Join-Path $resolvedProj (".claude\skills\" + $SkillName)) }
} elseif ($RequestedTargets -contains "all") {
    foreach ($agent in $AllAgents) {
        if (Test-AgentInstalled $agent) {
            $root = Get-AgentSkillsRoot $agent
            $Destinations += @{ Label = $agent; Path = (Join-Path $root $SkillName) }
        }
    }
    if ($Destinations.Count -eq 0) {
        $Destinations += @{ Label = "agents"; Path = (Join-Path $env:USERPROFILE (".agents\skills\" + $SkillName)) }
        $Destinations += @{ Label = "claude"; Path = (Join-Path $env:USERPROFILE (".claude\skills\" + $SkillName)) }
    }
} else {
    foreach ($agent in $RequestedTargets) {
        $root = Get-AgentSkillsRoot $agent
        $Destinations += @{ Label = $agent; Path = (Join-Path $root $SkillName) }
    }
}

$SourceFiles = Get-ChildItem $SourceDir -Recurse -File
$SourceHashes = @{}
foreach ($sf in $SourceFiles) {
    $rel = $sf.FullName.Substring($SourceDir.Length + 1)
    $SourceHashes[$rel] = (Get-FileHash $sf.FullName -Algorithm SHA256).Hash
}

$Failed = 0
foreach ($dest in $Destinations) {
    $label = $dest.Label
    $destPath = $dest.Path

    $existingMatches = $true
    if (Test-Path $destPath) {
        foreach ($rel in $SourceHashes.Keys) {
            $df = Join-Path $destPath $rel
            if (-not (Test-Path $df)) { $existingMatches = $false; break }
            $dh = (Get-FileHash $df -Algorithm SHA256).Hash
            if ($dh -ne $SourceHashes[$rel]) { $existingMatches = $false; break }
        }
    } else {
        $existingMatches = $false
    }

    if ($existingMatches) {
        Write-Host "[OK-UNCHANGED] $label -> $destPath" -ForegroundColor Green
        continue
    }

    if ((Test-Path $destPath) -and (-not $Force)) {
        Write-Host "[SKIP-EXISTS]  $label -> $destPath (already exists with different content; pass -Force to overwrite)" -ForegroundColor Yellow
        continue
    }

    if ($DryRun) {
        Write-Host "[DRY-RUN]      $label -> $destPath (would copy full $($SourceFiles.Count) files)" -ForegroundColor Cyan
        continue
    }

    New-Item -ItemType Directory -Force -Path $destPath | Out-Null
    foreach ($sf in $SourceFiles) {
        $rel = $sf.FullName.Substring($SourceDir.Length + 1)
        $targetFile = Join-Path $destPath $rel
        $targetParent = Split-Path -Parent $targetFile
        if (-not (Test-Path $targetParent)) {
            New-Item -ItemType Directory -Force -Path $targetParent | Out-Null
        }
        Copy-Item -Path $sf.FullName -Destination $targetFile -Force
    }

    $verified = $true
    foreach ($rel in $SourceHashes.Keys) {
        $targetFile = Join-Path $destPath $rel
        if (-not (Test-Path $targetFile)) { $verified = $false; break }
        $dh = (Get-FileHash $targetFile -Algorithm SHA256).Hash
        if ($dh -ne $SourceHashes[$rel]) { $verified = $false; break }
    }

    if ($verified) {
        Write-Host "[INSTALLED]    $label -> $destPath (SHA-256 verified)" -ForegroundColor Green
    } else {
        Write-Host "[FAILED]       $label -> $destPath (checksum mismatch)" -ForegroundColor Red
        $Failed++
    }
}

if ($Failed -gt 0) { exit 1 }
