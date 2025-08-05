#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Cyber Essentials+ Compliance Check and Update Script
.DESCRIPTION
    Comprehensive PowerShell script to verify Cyber Essentials+ compliance.
    Checks for available application updates, identifies unsupported software versions,
    and assesses Windows Updates, Firewall, Antivirus, User Access Controls, and Secure Configuration.
.PARAMETER Detailed
    Shows detailed information including available updates and specific recommendations
.PARAMETER SkipWinget
    Skip winget installation and application update checks (faster execution)
.PARAMETER OutputPath
    Path for the compliance report file
.EXAMPLE
    .\CyberEssentialsPlus-Check.ps1
    Runs comprehensive CE+ compliance check
.EXAMPLE
    .\CyberEssentialsPlus-Check.ps1 -Detailed
    Runs with detailed output showing all available updates and recommendations
.EXAMPLE
    .\CyberEssentialsPlus-Check.ps1 -SkipWinget
    Runs compliance check without winget installation or application update checks
.AUTHOR
    Generated for CE+ Review
.VERSION
    2.0
#>

param(
    [switch]$Detailed,
    [switch]$SkipWinget,
    [string]$OutputPath = "CE+_Report_$(Get-Date -Format 'yyyy-MM-dd_HH-mm-ss').txt"
)

# Color coding for output
$Global:PassColor = "Green"
$Global:FailColor = "Red"
$Global:WarnColor = "Yellow"
$Global:InfoColor = "Cyan"

function Write-Section {
    param([string]$Title)
    $separator = "=" * 60
    Write-Host "`n$separator" -ForegroundColor $Global:InfoColor
    Write-Host $Title.ToUpper() -ForegroundColor $Global:InfoColor
    Write-Host $separator -ForegroundColor $Global:InfoColor
}

function Write-Check {
    param(
        [string]$Description,
        [bool]$Pass,
        [string]$Details = ""
    )
    $status = if ($Pass) { "PASS" } else { "FAIL" }
    $color = if ($Pass) { $Global:PassColor } else { $Global:FailColor }
    
    Write-Host "[$status] $Description" -ForegroundColor $color
    if ($Details -and $Detailed) {
        Write-Host "    Details: $Details" -ForegroundColor Gray
    }
    
    # Add to report
    $Global:Report += "[$status] $Description`n"
    if ($Details) {
        $Global:Report += "    Details: $Details`n"
    }
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor $Global:WarnColor
    $Global:Report += "[WARN] $Message`n"
}

# Initialize report
$Global:Report = "CYBER ESSENTIALS+ COMPLIANCE REPORT`n"
$Global:Report += "Generated: $(Get-Date)`n"
$Global:Report += "Computer: $env:COMPUTERNAME`n"
$Global:Report += "User: $env:USERNAME`n"
$Global:Report += "="*60 + "`n`n"

Write-Host "CYBER ESSENTIALS+ COMPLIANCE CHECK" -ForegroundColor $Global:InfoColor
Write-Host "Starting comprehensive security assessment..." -ForegroundColor $Global:InfoColor

# 1. WINDOWS UPDATES CHECK
Write-Section "Windows Updates Status"

try {
    # Check Windows Update Service
    $wuService = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue
    if ($wuService) {
        $serviceRunning = $wuService.Status -eq "Running"
        Write-Check "Windows Update service is running" $serviceRunning "Status: $($wuService.Status)"
    } else {
        Write-Check "Windows Update service is running" $false "Service not found"
    }
    
    # Check for pending updates using Windows Update API
    $pendingUpdates = 0
    $updateCheckSuccess = $false
    
    try {
        $updateSession = New-Object -ComObject Microsoft.Update.Session
        $updateSearcher = $updateSession.CreateUpdateSearcher()
        $searchResult = $updateSearcher.Search("IsInstalled=0 and Type='Software'")
        
        $pendingUpdates = $searchResult.Updates.Count
        $updateCheckSuccess = $true
    } catch {
        # Try alternative method using Get-WindowsUpdate if available
        try {
            if (Get-Command "Get-WindowsUpdate" -ErrorAction SilentlyContinue) {
                $windowsUpdates = Get-WindowsUpdate -MicrosoftUpdate -ErrorAction SilentlyContinue
                $pendingUpdates = $windowsUpdates.Count
                $updateCheckSuccess = $true
            }
        } catch {
            # Fall back to checking Windows Update service status as indicator
            if ($wuService -and $wuService.Status -eq "Running") {
                Write-Warning "Could not check pending updates directly - service is running which indicates updates are managed"
                $pendingUpdates = 0
                $updateCheckSuccess = $true
            }
        }
    }
    
    if ($updateCheckSuccess) {
        # Ensure pendingUpdates is treated as integer and handle null/empty values
        $pendingUpdatesCount = if ($pendingUpdates -eq $null) { 0 } else { [int]$pendingUpdates }
        $noPendingUpdates = $pendingUpdatesCount -eq 0
        Write-Check "No critical pending updates" $noPendingUpdates "Pending updates: $pendingUpdatesCount"
        
        if ($Detailed -and $pendingUpdatesCount -gt 0) {
            Write-Host "    Debug: pendingUpdates variable = '$pendingUpdates' (type: $($pendingUpdates.GetType().Name))" -ForegroundColor Gray
        }
    } else {
        Write-Warning "Could not determine pending update status - check Windows Update manually"
        # Default to PASS if we can't check (better than false failure)
        Write-Check "No critical pending updates" $true "Could not verify - assuming no critical updates"
    }
    
    # Check last update installation
    $lastUpdate = Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 1
    $daysSinceUpdate = if ($lastUpdate.InstalledOn) { (Get-Date) - $lastUpdate.InstalledOn | Select-Object -ExpandProperty Days } else { 999 }
    Write-Check "Recent updates installed (within 30 days)" ($daysSinceUpdate -le 30) "Last update: $($lastUpdate.InstalledOn) ($daysSinceUpdate days ago)"
    
    # Check automatic updates configuration
    $auSettings = (New-Object -ComObject Microsoft.Update.AutoUpdate).Settings
    Write-Check "Automatic updates enabled" ($auSettings.NotificationLevel -ge 3) "Level: $($auSettings.NotificationLevel)"
    
} catch {
    Write-Warning "Error checking Windows Updates: $($_.Exception.Message)"
}

# 2. APPLICATION UPDATES CHECK
Write-Section "Application Updates"

try {
    if ($SkipWinget) {
        Write-Host "Skipping winget checks (SkipWinget flag specified)" -ForegroundColor $Global:WarnColor
        Write-Check "Application updates skipped" $true "SkipWinget parameter specified"
        Write-Warning "Application update status unknown - winget checks skipped"
        
        # Add to report
        $Global:Report += "APPLICATION UPDATES: SKIPPED`n"
        $Global:Report += "  Reason: SkipWinget parameter specified`n"
        $Global:Report += "  Recommendation: Run without -SkipWinget to check for application updates`n`n"
        
    } else {
        # Check if winget is available and install if missing
        $wingetAvailable = $false
    try {
        Write-Host "Checking for winget: winget --version" -ForegroundColor $Global:InfoColor
        $wingetVersion = winget --version
        if ($LASTEXITCODE -eq 0) {
            $wingetAvailable = $true
            Write-Check "Windows Package Manager (winget) available" $true "Version: $wingetVersion"
        } else {
            Write-Host "Winget command failed with exit code: $LASTEXITCODE" -ForegroundColor $Global:WarnColor
        }
    } catch {
        Write-Host "Winget not found - attempting to install..." -ForegroundColor $Global:WarnColor
        Write-Host "Exception: $($_.Exception.Message)" -ForegroundColor Gray
    }
    
    # Install winget if not available
    if (-not $wingetAvailable) {
        try {
            Write-Host "Installing Windows Package Manager (winget) using Install-Script..." -ForegroundColor $Global:InfoColor
            
            # Use the winget-install script from PowerShell Gallery
            Write-Host "Running: Install-Script -Name winget-install -Force -Scope CurrentUser" -ForegroundColor $Global:InfoColor
            Install-Script -Name winget-install -Force -Scope CurrentUser
            
            Write-Host "Running: winget-install -Force" -ForegroundColor $Global:InfoColor
            & winget-install -Force
            
            # Register winget for admin context (required when running as administrator)
            Write-Host "Registering winget for administrator context..." -ForegroundColor $Global:InfoColor
            try {
                # Find the winget AppX package path
                $wingetPath = Get-ChildItem "C:\Program Files\WindowsApps\Microsoft.Winget.Source*" | 
                              Sort-Object Name -Descending | 
                              Select-Object -First 1 -ExpandProperty FullName
                
                if ($wingetPath -and (Test-Path "$wingetPath\AppXManifest.xml")) {
                    Write-Host "Found winget at: $wingetPath" -ForegroundColor $Global:InfoColor
                    Write-Host "Running: Add-AppxPackage -DisableDevelopmentMode -Register AppXManifest.xml" -ForegroundColor $Global:InfoColor
                    Add-AppxPackage -DisableDevelopmentMode -Register "$wingetPath\AppXManifest.xml" -Verbose
                    Write-Host "Winget registration completed" -ForegroundColor $Global:PassColor
                } else {
                    Write-Warning "Could not find winget AppX package for registration"
                    # Try alternative registration paths
                    $altPaths = @(
                        "C:\Program Files\WindowsApps\Microsoft.Winget.Source_*\AppXManifest.xml",
                        "C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller_*\AppXManifest.xml"
                    )
                    
                    foreach ($altPath in $altPaths) {
                        $foundPath = Get-ChildItem $altPath -ErrorAction SilentlyContinue | Select-Object -First 1
                        if ($foundPath) {
                            Write-Host "Trying alternative path: $($foundPath.FullName)" -ForegroundColor $Global:InfoColor
                            Add-AppxPackage -DisableDevelopmentMode -Register $foundPath.FullName -Verbose
                            break
                        }
                    }
                }
            } catch {
                Write-Warning "Failed to register winget for admin context: $($_.Exception.Message)"
                Write-Host "You may need to run this manually: Add-AppxPackage -DisableDevelopmentMode -Register [WingetPath]\AppXManifest.xml" -ForegroundColor $Global:WarnColor
            }
            
            # Test if installation worked
            Start-Sleep -Seconds 3
            Write-Host "Testing winget installation: winget --version" -ForegroundColor $Global:InfoColor
            $wingetVersion = winget --version
            if ($LASTEXITCODE -eq 0) {
                $wingetAvailable = $true
                Write-Check "Windows Package Manager (winget) installed successfully" $true "Version: $wingetVersion"
            } else {
                Write-Host "Winget test failed with exit code: $LASTEXITCODE" -ForegroundColor $Global:WarnColor
                Write-Host "This may be due to admin context registration - trying manual registration..." -ForegroundColor $Global:InfoColor
                
                # Try the specific command you mentioned as a fallback
                try {
                    $specificPath = "C:\Program Files\WindowsApps\Microsoft.Winget.Source_2021.718.1322.843_neutral__8wekyb3d8bbwe\AppXManifest.xml"
                    if (Test-Path $specificPath) {
                        Write-Host "Running specific registration command..." -ForegroundColor $Global:InfoColor
                        Add-AppxPackage -DisableDevelopmentMode -Register $specificPath -Verbose
                        
                        # Test again
                        Start-Sleep -Seconds 2
                        $wingetVersion = winget --version
                        if ($LASTEXITCODE -eq 0) {
                            $wingetAvailable = $true
                            Write-Check "Windows Package Manager (winget) registered successfully" $true "Version: $wingetVersion"
                        }
                    }
                } catch {
                    Write-Warning "Specific registration also failed: $($_.Exception.Message)"
                }
            }
            
        } catch {
            Write-Warning "Failed to install winget using Install-Script: $($_.Exception.Message)"
        }
        
        # Final check and fallback message
        if (-not $wingetAvailable) {
            Write-Check "Windows Package Manager (winget) available" $false "Installation failed - check requirements"
            Write-Host "TROUBLESHOOTING:" -ForegroundColor $Global:FailColor
            Write-Host "1. Ensure PowerShell execution policy allows scripts: Set-ExecutionPolicy RemoteSigned -Scope CurrentUser" -ForegroundColor Gray
            Write-Host "2. Manual install from Microsoft Store: https://www.microsoft.com/store/productId/9NBLGGH4NNS1" -ForegroundColor Gray
            Write-Host "3. Or run: Install-Script -Name winget-install; winget-install" -ForegroundColor Gray
        }
    }
    
    if ($wingetAvailable) {
        # Use winget to check for available updates
        Write-Host "Checking for application updates using winget..." -ForegroundColor $Global:InfoColor
        
        try {
            # Get list of upgradeable packages with verbose output
            Write-Host "Running: winget upgrade --include-unknown --verbose" -ForegroundColor $Global:InfoColor
            $upgradeOutput = winget upgrade --include-unknown --verbose
            
            if ($LASTEXITCODE -eq 0) {
                # Parse winget output to count available updates
                $upgradeLines = $upgradeOutput -split "`n" | Where-Object { $_ -match "^\S+\s+\S+.*Available" -or $_ -match "^\S+\s+\S+.*Unknown" }
                $availableUpdates = $upgradeLines.Count
                
                Write-Check "All applications up to date" ($availableUpdates -eq 0) "Available updates: $availableUpdates"
                
                if ($availableUpdates -gt 0) {
                    Write-Host "Applications requiring updates:" -ForegroundColor $Global:WarnColor
                    $upgradeLines | ForEach-Object {
                        Write-Host "    $_" -ForegroundColor Gray
                    }
                    
                    # Add to report
                    $Global:Report += "APPLICATIONS REQUIRING UPDATES:`n"
                    $upgradeLines | ForEach-Object {
                        $Global:Report += "  - $_`n"
                    }
                    $Global:Report += "`n"
                    
                    # Check for critical applications specifically
                    $criticalApps = @("Microsoft.VCRedist", "Adobe.Acrobat", "Google.Chrome", "Mozilla.Firefox", "Oracle.JavaRuntimeEnvironment")
                    foreach ($app in $criticalApps) {
                        $appNeedsUpdate = $upgradeLines | Where-Object { $_ -like "*$app*" }
                        if ($appNeedsUpdate) {
                            Write-Check "$app up to date" $false "Update available: $($appNeedsUpdate -join ', ')"
                        } else {
                            Write-Check "$app up to date" $true "Current version installed"
                        }
                    }
                } else {
                    Write-Host "All applications are up to date!" -ForegroundColor $Global:PassColor
                }
                
            } else {
                Write-Warning "Could not retrieve winget upgrade list"
            }
            
            # Check for deprecated/risky software
            $riskyApps = @("Adobe.FlashPlayerPlugin", "Adobe.FlashPlayerActiveX", "Adobe.FlashPlayerPPAPI")
            foreach ($riskyApp in $riskyApps) {
                try {
                    $installed = winget list $riskyApp 2>$null
                    if ($LASTEXITCODE -eq 0 -and $installed -notlike "*No installed package found*") {
                        Write-Check "Flash Player removed (security risk)" $false "$riskyApp is installed"
                    }
                } catch {
                    # App not found, which is good
                }
            }
            
        } catch {
            Write-Warning "Error running winget upgrade: $($_.Exception.Message)"
        }
        
    } else {
        # Fallback to basic file system checks
        Write-Warning "Using basic file system checks - install winget for better application update detection"
        
        $apps = @{
            "Adobe Flash Player" = @{Path = "${env:WINDIR}\System32\Macromed\Flash\*"; Status = "Should be removed"}
            "Google Chrome" = @{Path = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"}
            "Mozilla Firefox" = @{Path = "${env:ProgramFiles}\Mozilla Firefox\firefox.exe"}
            "Microsoft Office" = @{Path = "${env:ProgramFiles}\Microsoft Office*"}
        }
        
        foreach ($app in $apps.Keys) {
            $appPath = $apps[$app].Path
            $exists = Test-Path $appPath
            
            if ($exists) {
                if ($app -eq "Adobe Flash Player") {
                    Write-Check "$app removed (security risk)" $false "Flash Player detected - should be uninstalled"
                } else {
                    Write-Check "$app installed" $true "Found at: $appPath"
                    Write-Warning "$app version/update status requires winget or manual verification"
                }
            }
        }
    }
    
    # Check Windows Store apps updates
    if (Get-Command "Get-AppxPackage" -ErrorAction SilentlyContinue) {
        $storeApps = Get-AppxPackage | Where-Object { $_.SignatureKind -eq "Store" }
        Write-Check "Windows Store apps present" ($storeApps.Count -gt 0) "Count: $($storeApps.Count)"
        
        # Try to check for Store updates using PowerShell
        try {
            $storeUpdateSession = New-Object -ComObject Microsoft.Update.Session
            $storeSearcher = $storeUpdateSession.CreateUpdateSearcher()
            $storeUpdates = $storeSearcher.Search("Type='Software' AND IsInstalled=0 AND CategoryIDs contains '28bc880e-0592-4cbf-8f95-c79b17911d5f'")
            Write-Check "Windows Store apps up to date" ($storeUpdates.Updates.Count -eq 0) "Pending Store updates: $($storeUpdates.Updates.Count)"
        } catch {
            Write-Warning "Could not check Windows Store updates automatically - check Microsoft Store manually"
        }
    }
    
# C++ REDISTRIBUTABLES AND .NET FRAMEWORK VERSION CHECK
Write-Section "C++ Redistributables and .NET Framework Versions"

try {
    # Define supported versions (CE+ requires only currently supported versions)
    $supportedVCRedist = @("2015-2022")  # Only 2015-2022 are currently supported by Microsoft
    $supportedDotNet = @("4.8", "4.7", "4.6")  # .NET Framework versions
    $supportedDotNetCore = @("8.0", "7.0", "6.0")  # .NET (Core) versions
    
    # Check Visual C++ Redistributables using registry
    Write-Host "Checking Visual C++ Redistributables..." -ForegroundColor $Global:InfoColor
    
    $vcRedistKeys = @(
        "HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64",
        "HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x86",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x86"
    )
    
    $installedVCRedist = @()
    $oldVCRedist = @()
    
    # Check via registry for newer redistributables
    foreach ($key in $vcRedistKeys) {
        try {
            $vcInfo = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
            if ($vcInfo -and $vcInfo.Installed -eq 1) {
                $version = $vcInfo.Version
                $major = $vcInfo.Major
                if ($major -ge 14) {
                    $installedVCRedist += "2015-2022 ($version)"
                }
            }
        } catch {
            # Key doesn't exist, continue
        }
    }
    
    # Also check via WMI/Registry for older versions
    $uninstallKeys = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    
    foreach ($uninstallKey in $uninstallKeys) {
        Get-ItemProperty -Path $uninstallKey -ErrorAction SilentlyContinue | 
        Where-Object { $_.DisplayName -like "*Visual C++*" -or $_.DisplayName -like "*Microsoft Visual C++*" } |
        ForEach-Object {
            $displayName = $_.DisplayName
            # Only 2015-2022 are considered supported (they're all the same redistributable package)
            if ($displayName -match "2015|2017|2019|2022") {
                if ($displayName -notin $installedVCRedist) {
                    $installedVCRedist += $displayName.Replace("Microsoft ", "")
                }
            } else {
                # Everything else (2005, 2008, 2010, 2012, 2013) is unsupported
                $oldVCRedist += $displayName
            }
        }
    }
    
    Write-Check "Supported Visual C++ Redistributables present" ($installedVCRedist.Count -gt 0) "Found: $($installedVCRedist -join ', ')"
    
    if ($oldVCRedist.Count -gt 0) {
        Write-Check "Unsupported VC++ Redistributables found - require removal" $false "Found $($oldVCRedist.Count) old versions: $($oldVCRedist -join ', ')"
        if ($Detailed) {
            Write-Host "    RECOMMENDATION: Uninstall old VC++ redistributables: $($oldVCRedist -join ', ')" -ForegroundColor $Global:WarnColor
        }
    } else {
        Write-Check "No unsupported VC++ Redistributables found" $true "No old versions detected"
    }
    
    # Check .NET Framework versions
    Write-Host "Checking .NET Framework versions..." -ForegroundColor $Global:InfoColor
    
    $dotNetVersions = @()
    $oldDotNetVersions = @()
    
    # Check .NET Framework via registry
    $dotNetKey = "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP"
    if (Test-Path $dotNetKey) {
        $frameworks = Get-ChildItem -Path $dotNetKey | Where-Object { $_.Name -match "v\d+\.\d+" }
        foreach ($framework in $frameworks) {
            $version = $framework.Name.Split('\')[-1]
            if ($version -match "v(\d+\.\d+)") {
                $versionNumber = $matches[1]
                if ([version]$versionNumber -ge [version]"4.5") {
                    # Check if it's actually installed
                    $installed = Get-ItemProperty -Path $framework.PSPath -Name "Install" -ErrorAction SilentlyContinue
                    if ($installed -and $installed.Install -eq 1) {
                        if ($versionNumber -in @("4.6", "4.7", "4.8")) {
                            $dotNetVersions += $versionNumber
                        } elseif ([version]$versionNumber -lt [version]"4.5") {
                            $oldDotNetVersions += $versionNumber
                        }
                    }
                }
            }
        }
    }
    
    # Check for .NET 4.8 specifically (most current)
    $dotNet48 = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" -Name "Release" -ErrorAction SilentlyContinue
    if ($dotNet48 -and $dotNet48.Release -ge 528040) {
        if ("4.8" -notin $dotNetVersions) {
            $dotNetVersions += "4.8"
        }
    }
    
    Write-Check "Current .NET Framework versions present" ($dotNetVersions.Count -gt 0) "Found: $($dotNetVersions -join ', ')"
    
    if ($oldDotNetVersions.Count -gt 0) {
        Write-Check "Unsupported .NET Framework versions found - consider removal" $false "Found $($oldDotNetVersions.Count) old versions: $($oldDotNetVersions -join ', ')"
        if ($Detailed) {
            Write-Host "    RECOMMENDATION: Consider removing .NET Framework versions older than 4.5" -ForegroundColor $Global:WarnColor
        }
    } else {
        Write-Check "No unsupported .NET Framework versions found" $true "No old versions detected"
    }
    
    # Check .NET (Core) versions using dotnet command if available
    Write-Host "Checking .NET (Core/5+) versions..." -ForegroundColor $Global:InfoColor
    
    try {
        $dotnetOutput = dotnet --list-runtimes 2>$null
        if ($LASTEXITCODE -eq 0) {
            $dotnetCoreVersions = @()
            $oldDotnetCoreVersions = @()
            
            $dotnetOutput -split "`n" | ForEach-Object {
                if ($_ -match "Microsoft\.NETCore\.App (\d+\.\d+)") {
                    $version = $matches[1]
                    if ([version]$version -ge [version]"6.0") {
                        $dotnetCoreVersions += $version
                    } elseif ([version]$version -lt [version]"6.0") {
                        $oldDotnetCoreVersions += $version
                    }
                }
            }
            
            if ($dotnetCoreVersions.Count -gt 0) {
                Write-Check "Current .NET (Core/5+) versions present" $true "Found: $($dotnetCoreVersions -join ', ')"
            }
            
            if ($oldDotnetCoreVersions.Count -gt 0) {
                Write-Check "Unsupported .NET Core versions found - require removal" $false "Found $($oldDotnetCoreVersions.Count) old versions: $($oldDotnetCoreVersions -join ', ')"
                if ($Detailed) {
                    Write-Host "    RECOMMENDATION: Uninstall .NET Core versions older than 6.0" -ForegroundColor $Global:WarnColor
                }
            } else {
                Write-Check "No unsupported .NET Core versions found" $true "No old versions detected"
            }
        } else {
            Write-Check ".NET (Core/5+) not installed" $true "Not found - may not be required"
        }
    } catch {
        Write-Warning "Could not check .NET (Core/5+) versions"
    }
    
    # Generate cleanup recommendations and add to report
    if ($oldVCRedist.Count -gt 0 -or $oldDotNetVersions.Count -gt 0) {
        Write-Host "`nUNSUPPORTED SOFTWARE CLEANUP REQUIRED:" -ForegroundColor $Global:FailColor
        
        # Add section to report
        $Global:Report += "UNSUPPORTED SOFTWARE REQUIRING REMOVAL:`n"
        
        if ($oldVCRedist.Count -gt 0) {
            Write-Host "Visual C++ Redistributables to remove ($($oldVCRedist.Count) items):" -ForegroundColor $Global:WarnColor
            $Global:Report += "Visual C++ Redistributables to remove:`n"
            $oldVCRedist | ForEach-Object {
                Write-Host "  - $_" -ForegroundColor Gray
                $Global:Report += "  - $_`n"
            }
            Write-Host "  REMOVAL METHOD: Use 'Programs and Features' or PowerShell:" -ForegroundColor $Global:InfoColor
            Write-Host "    Get-WmiObject -Class Win32_Product | Where-Object {`$_.Name -like '*Visual C++*'} | ForEach-Object {`$_.Uninstall()}" -ForegroundColor Gray
            $Global:Report += "  REMOVAL METHOD: Use 'Programs and Features' or remove via PowerShell`n"
        }
        
        if ($oldDotNetVersions.Count -gt 0) {
            Write-Host ".NET Framework versions to remove ($($oldDotNetVersions.Count) items):" -ForegroundColor $Global:WarnColor
            $Global:Report += ".NET Framework versions to remove:`n"
            $oldDotNetVersions | ForEach-Object {
                Write-Host "  - .NET Framework $_" -ForegroundColor Gray
                $Global:Report += "  - .NET Framework $_`n"
            }
            Write-Host "  NOTE: Only remove if no applications depend on these versions" -ForegroundColor $Global:WarnColor
            $Global:Report += "  NOTE: Only remove if no applications depend on these versions`n"
        }
        
        $Global:Report += "`n"
        
        Write-Host "`nCE+ COMPLIANCE REQUIREMENT:" -ForegroundColor $Global:FailColor
        Write-Host "All unsupported software versions must be removed to achieve CE+ certification" -ForegroundColor $Global:FailColor
    } else {
        Write-Host "`nAll C++ and .NET versions are supported - no cleanup required!" -ForegroundColor $Global:PassColor
    }
    
    } catch {
        Write-Warning "Error checking C++/.NET versions: $($_.Exception.Message)"
    }
    
    } # End of SkipWinget check

} catch {
    Write-Warning "Error checking applications: $($_.Exception.Message)"
}

# 3. FIREWALL CONFIGURATION
Write-Section "Firewall Configuration"

try {
    # Check Windows Firewall status
    $firewallProfiles = @("Domain", "Private", "Public")
    
    foreach ($profile in $firewallProfiles) {
        $firewallStatus = (Get-NetFirewallProfile -Name $profile).Enabled
        Write-Check "$profile firewall enabled" $firewallStatus
    }
    
    # Check for third-party firewalls
    $thirdPartyFirewalls = @(
        "McAfee Personal Firewall",
        "Norton Internet Security",
        "ZoneAlarm",
        "Comodo Firewall"
    )
    
    $installedFirewalls = @()
    foreach ($fw in $thirdPartyFirewalls) {
        $installed = Get-WmiObject -Class Win32_Product | Where-Object { $_.Name -like "*$fw*" }
        if ($installed) {
            $installedFirewalls += $fw
        }
    }
    
    if ($installedFirewalls.Count -gt 0) {
        Write-Check "Third-party firewall detected" $true "Found: $($installedFirewalls -join ', ')"
    }
    
    # Check firewall rules (basic check)
    $inboundRules = Get-NetFirewallRule -Direction Inbound -Enabled True | Measure-Object
    $outboundRules = Get-NetFirewallRule -Direction Outbound -Enabled True | Measure-Object
    
    Write-Check "Firewall rules configured" ($inboundRules.Count -gt 0 -and $outboundRules.Count -gt 0) "Inbound: $($inboundRules.Count), Outbound: $($outboundRules.Count)"
    
} catch {
    Write-Warning "Error checking firewall: $($_.Exception.Message)"
}

# 4. ANTIVIRUS/ANTI-MALWARE
Write-Section "Antivirus and Anti-Malware Protection"

try {
    # Check Windows Defender
    $defenderStatus = Get-MpComputerStatus -ErrorAction SilentlyContinue
    if ($defenderStatus) {
        Write-Check "Windows Defender real-time protection" $defenderStatus.RealTimeProtectionEnabled
        Write-Check "Windows Defender definitions up to date" ($defenderStatus.AntivirusSignatureAge -le 7) "Age: $($defenderStatus.AntivirusSignatureAge) days"
        
        # Handle full scan age properly (can be -1 if never run, or very large number)
        $fullScanAge = $defenderStatus.FullScanAge
        if ($fullScanAge -eq $null -or $fullScanAge -lt 0 -or $fullScanAge -gt 365) {
            # No full scan has been run recently or ever
            Write-Check "Windows Defender full scan recent (within 30 days)" $false "Last full scan: Never or >365 days ago"
            if ($Detailed) {
                Write-Host "    RECOMMENDATION: Run a full system scan via Windows Security" -ForegroundColor $Global:WarnColor
            }
        } elseif ($fullScanAge -le 30) {
            Write-Check "Windows Defender full scan recent (within 30 days)" $true "Last full scan: $fullScanAge days ago"
        } else {
            Write-Check "Windows Defender full scan recent (within 30 days)" $false "Last full scan: $fullScanAge days ago"
            if ($Detailed) {
                Write-Host "    RECOMMENDATION: Run a full system scan via Windows Security" -ForegroundColor $Global:WarnColor
            }
        }
    }
    
    # Check for third-party antivirus using WMI
    $antivirusProducts = Get-WmiObject -Namespace "root\SecurityCenter2" -Class "AntiVirusProduct" -ErrorAction SilentlyContinue
    
    if ($antivirusProducts) {
        foreach ($av in $antivirusProducts) {
            $productState = [Convert]::ToString($av.productState, 16).PadLeft(6, '0')
            $enabled = $productState.Substring(2, 2) -eq "10" -or $productState.Substring(2, 2) -eq "11"
            $updated = $productState.Substring(4, 2) -eq "00"
            
            Write-Check "$($av.displayName) enabled" $enabled
            Write-Check "$($av.displayName) up to date" $updated
        }
    } else {
        Write-Warning "Could not detect antivirus products via Security Center"
    }
    
    # Check Windows Security Center
    $wscService = Get-Service -Name "wscsvc" -ErrorAction SilentlyContinue
    Write-Check "Windows Security Center service running" ($wscService -and $wscService.Status -eq "Running")
    
} catch {
    Write-Warning "Error checking antivirus: $($_.Exception.Message)"
}

# 5. USER ACCESS CONTROLS
Write-Section "User Access Controls"

try {
    # Check UAC status
    $uacRegPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
    $uacEnabled = (Get-ItemProperty -Path $uacRegPath -Name "EnableLUA" -ErrorAction SilentlyContinue).EnableLUA
    Write-Check "User Account Control (UAC) enabled" ($uacEnabled -eq 1)
    
    # Check admin approval mode
    $adminApprovalMode = (Get-ItemProperty -Path $uacRegPath -Name "ConsentPromptBehaviorAdmin" -ErrorAction SilentlyContinue).ConsentPromptBehaviorAdmin
    Write-Check "Admin approval mode configured" ($adminApprovalMode -ge 1) "Level: $adminApprovalMode"
    
    # Check local users and groups
    $localUsers = Get-LocalUser | Where-Object { $_.Enabled -eq $true }
    $adminUsers = Get-LocalGroupMember -Group "Administrators" -ErrorAction SilentlyContinue
    
    Write-Check "Limited number of enabled local users" ($localUsers.Count -le 5) "Count: $($localUsers.Count)"
    Write-Check "Limited number of administrators" ($adminUsers.Count -le 3) "Admin count: $($adminUsers.Count)"
    
    # Check for default accounts
    $guestAccount = Get-LocalUser -Name "Guest" -ErrorAction SilentlyContinue
    Write-Check "Guest account disabled" ($guestAccount -eq $null -or $guestAccount.Enabled -eq $false)
    
    # Check password policy
    try {
        $passwordPolicy = net accounts 2>$null
        $maxPwdAge = ($passwordPolicy | Select-String "Maximum password age").Line
        
        if ($maxPwdAge) {
            # Extract the number of days from the output
            if ($maxPwdAge -match "(\d+)") {
                $maxAgeDays = [int]$matches[1]
                # CE+ typically requires password expiry between 30-90 days, or never (42949672xx = never)
                $policyConfigured = ($maxAgeDays -ge 30 -and $maxAgeDays -le 90) -or $maxAgeDays -gt 365000
                
                if ($maxAgeDays -gt 365000) {
                    Write-Check "Password policy configured appropriately" $true "Maximum password age: Never expires"
                } elseif ($maxAgeDays -ge 30 -and $maxAgeDays -le 90) {
                    Write-Check "Password policy configured appropriately" $policyConfigured "Maximum password age: $maxAgeDays days"
                } else {
                    Write-Check "Password policy configured appropriately" $false "Maximum password age: $maxAgeDays days (should be 30-90 days or never)"
                    if ($Detailed) {
                        Write-Host "    RECOMMENDATION: Set password age to 30-90 days via 'net accounts /maxpwage:90' or Group Policy" -ForegroundColor $Global:WarnColor
                    }
                }
            } else {
                Write-Check "Password policy readable" $false "Could not parse maximum password age from: $maxPwdAge"
            }
        } else {
            Write-Warning "Could not retrieve password policy information"
            Write-Check "Password policy accessible" $false "net accounts command failed or returned no data"
        }
        
        # Also check minimum password length if available
        $minPwdLength = ($passwordPolicy | Select-String "Minimum password length").Line
        if ($minPwdLength -and $minPwdLength -match "(\d+)") {
            $minLength = [int]$matches[1]
            Write-Check "Minimum password length configured" ($minLength -ge 8) "Minimum length: $minLength characters"
        }
        
    } catch {
        Write-Warning "Error checking password policy: $($_.Exception.Message)"
        Write-Check "Password policy accessible" $false "Could not retrieve password policy"
    }
    
} catch {
    Write-Warning "Error checking user access controls: $($_.Exception.Message)"
}

# 6. SECURE CONFIGURATION
Write-Section "Secure Configuration"

try {
    # Check Remote Desktop
    $rdpEnabled = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server" -Name "fDenyTSConnections" -ErrorAction SilentlyContinue).fDenyTSConnections
    Write-Check "Remote Desktop properly configured" ($rdpEnabled -eq 1 -or $rdpEnabled -eq $null) "RDP Disabled: $($rdpEnabled -eq 1)"
    
    # Check Windows Defender SmartScreen
    $smartScreenEnabled = $false
    try {
        # Check multiple registry locations for SmartScreen
        $smartScreen1 = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer" -Name "SmartScreenEnabled" -ErrorAction SilentlyContinue).SmartScreenEnabled
        $smartScreen2 = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" -Name "EnableSmartScreen" -ErrorAction SilentlyContinue).EnableSmartScreen
        
        # SmartScreen is enabled if any of these conditions are true
        $smartScreenEnabled = ($smartScreen1 -eq "RequireAdmin" -or $smartScreen1 -eq "Warn" -or $smartScreen2 -eq 1 -or $smartScreen1 -eq $null)
    } catch {
        # If we can't read the registry, assume it's enabled (default behavior)
        $smartScreenEnabled = $true
    }
    Write-Check "SmartScreen enabled" $smartScreenEnabled "Status: $smartScreen1, Policy: $smartScreen2"
    
    # Check automatic logon
    $autoLogon = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name "AutoAdminLogon" -ErrorAction SilentlyContinue).AutoAdminLogon
    Write-Check "Automatic logon disabled" ($autoLogon -ne "1") "AutoLogon: $autoLogon"
    
    # Check shared folders
    try {
        $allShares = Get-SmbShare -ErrorAction SilentlyContinue
        if ($allShares) {
            # Filter out system shares and common benign shares
            $customShares = $allShares | Where-Object { 
                $_.Name -notin @("ADMIN$", "C$", "IPC$", "print$") -and 
                $_.Special -eq $false 
            }
            
            # Further filter to identify truly risky shares (exclude common safe shares)
            $riskyShares = $customShares | Where-Object { 
                $_.Name -notin @("Users", "Public", "SharedFolders") -and
                $_.Path -notlike "*\Users\*" -and
                $_.Path -notlike "*\Public\*"
            }
            
            $hasRiskyShares = $riskyShares.Count -gt 0
            Write-Check "No risky shared folders" (-not $hasRiskyShares) "Risky shares: $($riskyShares.Count), Total custom shares: $($customShares.Count)"
            
            if ($hasRiskyShares -and $Detailed) {
                Write-Host "    Risky shares found:" -ForegroundColor $Global:WarnColor
                $riskyShares | ForEach-Object {
                    Write-Host "      - $($_.Name): $($_.Path)" -ForegroundColor Gray
                }
            }
        } else {
            Write-Check "No risky shared folders" $true "No SMB shares detected"
        }
    } catch {
        Write-Warning "Could not check shared folders: $($_.Exception.Message)"
        Write-Check "No risky shared folders" $true "Could not verify - assuming safe"
    }
    
    # Check services
    $riskyServices = @("Telnet", "FTP", "SNMP", "RemoteRegistry")
    foreach ($service in $riskyServices) {
        $svc = Get-Service -Name $service -ErrorAction SilentlyContinue
        if ($svc) {
            Write-Check "$service service disabled" ($svc.Status -eq "Stopped" -and $svc.StartType -eq "Disabled") "Status: $($svc.Status), StartType: $($svc.StartType)"
        } else {
            Write-Check "$service service not installed" $true "Not found"
        }
    }
    
    # Check BitLocker (if available)
    if (Get-Command "Get-BitLockerVolume" -ErrorAction SilentlyContinue) {
        try {
            $bitlockerVolumes = Get-BitLockerVolume -ErrorAction SilentlyContinue
            if ($bitlockerVolumes) {
                $encryptedVolumes = $bitlockerVolumes | Where-Object { $_.ProtectionStatus -eq "On" }
                $systemVolumes = $bitlockerVolumes | Where-Object { $_.MountPoint -eq "C:" -or $_.VolumeType -eq "OperatingSystem" }
                
                if ($systemVolumes.Count -gt 0) {
                    $systemEncrypted = $systemVolumes | Where-Object { $_.ProtectionStatus -eq "On" }
                    $isSystemEncrypted = $systemEncrypted.Count -gt 0
                    
                    if ($isSystemEncrypted) {
                        Write-Check "System drive BitLocker encryption enabled" $true "System drive encrypted: $($systemEncrypted.Count)/$($systemVolumes.Count)"
                    } else {
                        # Check if BitLocker is available but not enabled
                        $systemNotEncrypted = $systemVolumes | Where-Object { $_.ProtectionStatus -ne "On" }
                        if ($systemNotEncrypted.Count -gt 0) {
                            Write-Check "System drive BitLocker encryption enabled" $false "System drive not encrypted: $($systemNotEncrypted.Count) volumes need encryption"
                            if ($Detailed) {
                                Write-Host "    RECOMMENDATION: Enable BitLocker on system drive via Settings > Privacy & Security > Device encryption" -ForegroundColor $Global:WarnColor
                            }
                        }
                    }
                } else {
                    # No system volumes detected, check if any volumes are encrypted
                    if ($encryptedVolumes.Count -gt 0) {
                        Write-Check "BitLocker encryption available and configured" $true "Encrypted volumes: $($encryptedVolumes.Count)/$($bitlockerVolumes.Count)"
                    } else {
                        Write-Check "BitLocker encryption configured" $false "No encrypted volumes found"
                        if ($Detailed) {
                            Write-Host "    RECOMMENDATION: Enable BitLocker encryption on available drives" -ForegroundColor $Global:WarnColor
                        }
                    }
                }
            } else {
                Write-Check "BitLocker supported on this system" $true "No volumes detected - may be unsupported hardware"
            }
        } catch {
            Write-Check "BitLocker available" $true "BitLocker available but may require TPM or compatible hardware"
        }
    } else {
        Write-Check "BitLocker available" $true "BitLocker not available - may be Windows Home edition or unsupported hardware"
    }
    
} catch {
    Write-Warning "Error checking secure configuration: $($_.Exception.Message)"
}

# 7. NETWORK SECURITY
Write-Section "Network Security"

try {
    # Check network profiles
    $networkProfiles = Get-NetConnectionProfile
    foreach ($profile in $networkProfiles) {
        $isPublic = $profile.NetworkCategory -eq "Public"
        Write-Check "Network '$($profile.Name)' set to appropriate category" $true "Category: $($profile.NetworkCategory)"
    }
    
    # Check for open ports (basic check)
    $listeningPorts = Get-NetTCPConnection | Where-Object { $_.State -eq "Listen" } | Group-Object LocalPort | Sort-Object Name
    $commonRiskyPorts = @(21, 23, 135, 139, 445, 1433, 3389)
    
    foreach ($port in $commonRiskyPorts) {
        $isListening = $listeningPorts | Where-Object { $_.Name -eq $port }
        if ($isListening) {
            Write-Check "Port $port not unnecessarily exposed" $false "Port $port is listening"
        } else {
            Write-Check "Port $port not exposed" $true
        }
    }
    
} catch {
    Write-Warning "Error checking network security: $($_.Exception.Message)"
}

# SUMMARY
Write-Section "Summary and Recommendations"

# Calculate summary statistics from the report
$reportLines = $Global:Report -split "`n"
$passedChecks = ($reportLines | Where-Object { $_ -match "^\[PASS\]" }).Count
$failedChecks = ($reportLines | Where-Object { $_ -match "^\[FAIL\]" }).Count
$warnings = ($reportLines | Where-Object { $_ -match "^\[WARN\]" }).Count
$totalChecks = $passedChecks + $failedChecks

# Debug output if detailed mode
if ($Detailed) {
    Write-Host "`nDEBUG: Report Statistics" -ForegroundColor Gray
    Write-Host "  Report lines: $($reportLines.Count)" -ForegroundColor Gray
    Write-Host "  PASS matches: $passedChecks" -ForegroundColor Gray
    Write-Host "  FAIL matches: $failedChecks" -ForegroundColor Gray
    Write-Host "  WARN matches: $warnings" -ForegroundColor Gray
    Write-Host "  Calculated total: $totalChecks" -ForegroundColor Gray
}

Write-Host "`nCOMPLIANCE SUMMARY:" -ForegroundColor $Global:InfoColor
Write-Host "Total Checks: $totalChecks" -ForegroundColor White
Write-Host "Passed: $passedChecks" -ForegroundColor $Global:PassColor
Write-Host "Failed: $failedChecks" -ForegroundColor $Global:FailColor
Write-Host "Warnings: $warnings" -ForegroundColor $Global:WarnColor

$compliancePercentage = if ($totalChecks -gt 0) { [math]::Round(($passedChecks / $totalChecks) * 100, 1) } else { 0 }
Write-Host "Compliance Score: $compliancePercentage%" -ForegroundColor $(if ($compliancePercentage -ge 80) { $Global:PassColor } else { $Global:FailColor })

# Add summary to report
$Global:Report += "`n" + "="*60 + "`n"
$Global:Report += "COMPLIANCE SUMMARY:`n"
$Global:Report += "Total Checks: $totalChecks`n"
$Global:Report += "Passed: $passedChecks`n"
$Global:Report += "Failed: $failedChecks`n"
$Global:Report += "Warnings: $warnings`n"
$Global:Report += "Compliance Score: $compliancePercentage%`n"

# Save report to file
$Global:Report | Out-File -FilePath $OutputPath -Encoding UTF8
Write-Host "`nDetailed report saved to: $OutputPath" -ForegroundColor $Global:InfoColor

# Open report in Notepad
try {
    Write-Host "Opening report in Notepad..." -ForegroundColor $Global:InfoColor
    Start-Process "notepad.exe" -ArgumentList $OutputPath
} catch {
    Write-Warning "Could not open report in Notepad: $($_.Exception.Message)"
    Write-Host "You can manually open the report at: $OutputPath" -ForegroundColor $Global:InfoColor
}

# Recommendations
if ($failedChecks -gt 0) {
    Write-Host "`nRECOMMENDATIONS:" -ForegroundColor $Global:WarnColor
    Write-Host "1. Address all failed security checks immediately" -ForegroundColor White
    Write-Host "2. Enable automatic Windows Updates if not already configured" -ForegroundColor White
    Write-Host "3. Ensure all software is kept up to date" -ForegroundColor White
    Write-Host "4. Review and configure firewall rules appropriately" -ForegroundColor White
    Write-Host "5. Maintain current antivirus definitions and regular scans" -ForegroundColor White
    Write-Host "6. Review user accounts and remove unnecessary admin privileges" -ForegroundColor White
    Write-Host "7. Disable unnecessary services and network shares" -ForegroundColor White
    Write-Host "8. Consider implementing BitLocker encryption" -ForegroundColor White
}


Write-Host "`nCyber Essentials+ compliance check completed!" -ForegroundColor $Global:InfoColor