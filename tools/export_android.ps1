param(
	[string]$GodotPath = "",
	[switch]$Install
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
	$localGodot = Join-Path $projectRoot ".godot_runtime\godot-4.8-check\Godot_v4.8-stable_win64_console.exe"
	if (Test-Path $localGodot) {
		$GodotPath = $localGodot
	} else {
		$godotCommand = Get-Command godot -ErrorAction SilentlyContinue
		if ($godotCommand -eq $null) {
			throw "Godot 4.8 was not found. Pass its console executable with -GodotPath."
		}
		$GodotPath = $godotCommand.Source
	}
}
if (-not (Test-Path $GodotPath)) {
	throw "Godot executable not found: $GodotPath"
}

$jdkCandidates = @()
if (-not [string]::IsNullOrWhiteSpace($env:JAVA_HOME)) {
	$jdkCandidates += $env:JAVA_HOME
}
foreach ($jdkRoot in @("C:\Program Files\Eclipse Adoptium", "C:\Program Files\Java")) {
	if (Test-Path $jdkRoot) {
		$jdkCandidates += Get-ChildItem $jdkRoot -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName
	}
}

$compatibleJdk = ""
foreach ($candidate in ($jdkCandidates | Select-Object -Unique)) {
	$javaExecutable = Join-Path $candidate "bin\java.exe"
	if (-not (Test-Path $javaExecutable)) {
		continue
	}
	$versionProcessInfo = New-Object System.Diagnostics.ProcessStartInfo
	$versionProcessInfo.FileName = $javaExecutable
	$versionProcessInfo.Arguments = "-version"
	$versionProcessInfo.UseShellExecute = $false
	$versionProcessInfo.RedirectStandardError = $true
	$versionProcessInfo.RedirectStandardOutput = $true
	$versionProcess = [System.Diagnostics.Process]::Start($versionProcessInfo)
	$versionOutput = $versionProcess.StandardError.ReadToEnd() + $versionProcess.StandardOutput.ReadToEnd()
	$versionProcess.WaitForExit()
	if ($versionOutput -match 'version "([0-9]+)') {
		$javaMajor = [int]$Matches[1]
		if ($javaMajor -ge 17 -and $javaMajor -le 24) {
			$compatibleJdk = $candidate
			break
		}
	}
}
if ([string]::IsNullOrWhiteSpace($compatibleJdk)) {
	throw "A JDK version from 17 through 24 is required. Install JDK 17, then run this script again."
}
$env:JAVA_HOME = $compatibleJdk
$env:Path = (Join-Path $compatibleJdk "bin") + ";" + $env:Path

$sdkRoot = $env:ANDROID_HOME
if ([string]::IsNullOrWhiteSpace($sdkRoot) -or -not (Test-Path (Join-Path $sdkRoot "platform-tools\adb.exe"))) {
	$sdkRoot = Join-Path $env:LOCALAPPDATA "Android\Sdk"
}
if (-not (Test-Path (Join-Path $sdkRoot "platform-tools\adb.exe"))) {
	throw "Android SDK was not found. Set ANDROID_HOME to your Android SDK folder."
}
$env:ANDROID_HOME = $sdkRoot
$env:ANDROID_SDK_ROOT = $sdkRoot

$outputPath = Join-Path $projectRoot "build\android\KhudaiKing-debug.apk"
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $outputPath) | Out-Null
Push-Location $projectRoot
try {
	& $GodotPath --headless --path . --export-debug "Android" $outputPath
	if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outputPath)) {
		throw "Android export failed. Review the Gradle output above."
	}

	Write-Output "APK ready: $outputPath"
	if ($Install) {
		$adb = Join-Path $sdkRoot "platform-tools\adb.exe"
		$deviceList = & $adb devices
		$connectedDevices = @($deviceList | Where-Object { $_ -match '^\S+\s+device(\s|$)' })
		if ($connectedDevices.Count -eq 0) {
			throw "APK exported, but adb sees no device. Connect a phone, enable USB debugging, accept its RSA prompt, then rerun with -Install."
		}
		& $adb install -r $outputPath
		if ($LASTEXITCODE -ne 0) {
			throw "APK exported, but adb could not install it. Check the phone's USB debugging prompt."
		}
		Write-Output "Installed Khudai King on the connected Android device."
	}
} finally {
	Pop-Location
}
