# WinGet Auto-Update Script with Intune Self-Deployment
# This script installs itself and sets up automatic winget updates on user login
# Creates and maintains 7 days of update logs
# Designed for deployment via Microsoft Intune

param(
    [switch]$Install,
    [switch]$Uninstall,
    [switch]$RunUpdate
)

# Set execution policy for current session if needed
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process -Force

# Configuration
$ScriptName = "WingetAutoUpdate.ps1"
$InstallPath = "$env:ProgramData\WingetAutoUpdate"
$ScriptPath = Join-Path $InstallPath $ScriptName
$TaskName = "WinGet Auto Update on Login"

# Define log directory and file paths
$LogDir = "$env:LOCALAPPDATA\WingetAutoUpdate"
$LogFile = Join-Path $LogDir "winget-update-$(Get-Date -Format 'yyyy-MM-dd').log"

# Create log directory if it doesn't exist
if (-not (Test-Path $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

# Function to write to log with timestamp
function Write-LogMessage {
    param([string]$Message, [string]$Level = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $LogEntry = "[$Timestamp] [$Level] $Message"
    Write-Host $LogEntry
    Add-Content -Path $LogFile -Value $LogEntry
}

# Function to clean old log files (keep only 7 days)
function Remove-OldLogs {
    $CutoffDate = (Get-Date).AddDays(-7)
    Get-ChildItem -Path $LogDir -Filter "winget-update-*.log" | 
        Where-Object { $_.CreationTime -lt $CutoffDate } |
        Remove-Item -Force
    Write-LogMessage "Cleaned up log files older than 7 days"
}

# Function to install the script and create scheduled task
function Install-WingetAutoUpdate {
    try {
        Write-Host "Installing WinGet Auto-Update script..."
        
        # Create installation directory
        if (-not (Test-Path $InstallPath)) {
            New-Item -ItemType Directory -Path $InstallPath -Force | Out-Null
            Write-Host "Created installation directory: $InstallPath"
        }
        
        # Copy script to installation location
        Copy-Item -Path $PSCommandPath -Destination $ScriptPath -Force
        Write-Host "Script installed to: $ScriptPath"
        
        # Create scheduled task for all users
        $TaskAction = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`" -RunUpdate"
        $TaskTrigger = New-ScheduledTaskTrigger -AtLogOn
        $TaskPrincipal = New-ScheduledTaskPrincipal -GroupId "Users" -RunLevel Limited
        $TaskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -DontStopOnIdleEnd
        
        # Remove existing task if it exists
        if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
            Write-Host "Removed existing scheduled task"
        }
        
        # Register new task
        Register-ScheduledTask -TaskName $TaskName -Action $TaskAction -Trigger $TaskTrigger -Principal $TaskPrincipal -Settings $TaskSettings -Description "Automatically updates all applications using WinGet when a user logs in"
        Write-Host "Scheduled task '$TaskName' created successfully"
        
        # Test winget availability
        $wingetPath = Get-Command winget -ErrorAction SilentlyContinue
        if ($wingetPath) {
            Write-Host "WinGet is available at: $($wingetPath.Source)"
        } else {
            Write-Warning "WinGet is not currently available. The script will attempt to use it when users log in."
        }
        
        Write-Host "Installation completed successfully!"
        return 0
    }
    catch {
        Write-Error "Installation failed: $($_.Exception.Message)"
        return 1
    }
}

# Function to uninstall the script and remove scheduled task
function Uninstall-WingetAutoUpdate {
    try {
        Write-Host "Uninstalling WinGet Auto-Update script..."
        
        # Remove scheduled task
        if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
            Write-Host "Scheduled task '$TaskName' removed"
        }
        
        # Remove installation directory
        if (Test-Path $InstallPath) {
            Remove-Item -Path $InstallPath -Recurse -Force
            Write-Host "Installation directory removed: $InstallPath"
        }
        
        Write-Host "Uninstallation completed successfully!"
        return 0
    }
    catch {
        Write-Error "Uninstallation failed: $($_.Exception.Message)"
        return 1
    }
}

# Function to parse winget upgrade list output and extract app details
function Get-AvailableUpdates {
    param([string]$Scope = "")
    
    try {
        $contextName = if ($Scope) { "$Scope context" } else { "all contexts (no scope)" }
        Write-LogMessage "Executing winget upgrade command for $contextName" "INFO"
        
        if ($Scope) {
            $upgradeOutput = & winget upgrade --scope $Scope --accept-source-agreements 2>&1
        } else {
            $upgradeOutput = & winget upgrade --accept-source-agreements 2>&1
        }
        
        # Log the exit code and raw output for debugging
        Write-LogMessage "Winget upgrade exit code: $LASTEXITCODE" "INFO"
        if ($upgradeOutput) {
            Write-LogMessage "Raw winget output length: $($upgradeOutput.Length) characters" "INFO"
            # Log first few lines for debugging
            $outputLines = $upgradeOutput -split "`n"
            $previewLines = $outputLines | Select-Object -First 10
            foreach ($line in $previewLines) {
                if ($line.Trim()) {
                    Write-LogMessage "Winget output: $line" "INFO"
                }
            }
        } else {
            Write-LogMessage "No output from winget upgrade command" "WARNING"
        }
        
        $updates = @()
        
        # Check for different exit codes and handle accordingly
        if ($LASTEXITCODE -eq 0 -and $upgradeOutput) {
            $lines = $upgradeOutput -split "`n"
            $headerFound = $false
            $dataStarted = $false
            
            Write-LogMessage "Processing $($lines.Count) lines of output" "INFO"
            
            for ($i = 0; $i -lt $lines.Count; $i++) {
                $line = $lines[$i]
                
                # Look for the header line with dashes (more flexible matching)
                if ($line -match "^-+(\s+-+)*") {
                    $headerFound = $true
                    $dataStarted = $true
                    Write-LogMessage "Found header line at position $i" "INFO"
                    continue
                }
                
                # Process app lines after header
                if ($headerFound -and $dataStarted -and $line.Trim()) {
                    # Skip summary lines
                    if ($line -match "^\d+\s+upgrades? available" -or $line -match "^The following packages" -or $line -match "^Name\s+") {
                        continue
                    }
                    
                    # Try different parsing methods
                    $parts = $line -split '\s{2,}' | Where-Object { $_.Trim() }
                    
                    if ($parts.Count -ge 2) {
                        $update = @{
                            Name = $parts[0].Trim()
                            Id = if ($parts.Count -ge 2) { $parts[1].Trim() } else { $parts[0].Trim() }
                            Version = if ($parts.Count -ge 3) { $parts[2].Trim() } else { "Unknown" }
                            Available = if ($parts.Count -ge 4) { $parts[3].Trim() } else { "Unknown" }
                            Source = if ($parts.Count -ge 5) { $parts[4].Trim() } else { "winget" }
                        }
                        $updates += $update
                        Write-LogMessage "Parsed update: $($update.Name) | $($update.Id) | $($update.Version) -> $($update.Available)" "INFO"
                    }
                }
            }
        } elseif ($LASTEXITCODE -eq -1978335189) {
            # No packages found to upgrade
            Write-LogMessage "No packages found to upgrade (winget exit code: $LASTEXITCODE)" "INFO"
        } else {
            Write-LogMessage "Winget command failed with exit code: $LASTEXITCODE" "WARNING"
            if ($upgradeOutput) {
                Write-LogMessage "Error output: $($upgradeOutput -join "`n")" "WARNING"
            }
        }
        
        Write-LogMessage "Parsed $($updates.Count) available updates from winget output" "INFO"
        return $updates
    }
    catch {
        Write-LogMessage "Error parsing available updates for $contextName context: $($_.Exception.Message)" "ERROR"
        return @()
    }
}

# Function to update apps in specified scope
function Update-WingetApps {
    param([string]$Scope = "")
    
    $contextName = if ($Scope) { "$Scope context" } else { "all contexts (no scope)" }
    Write-LogMessage "Starting winget update for $contextName"
    
    try {
        # Check if winget is available
        $wingetPath = Get-Command winget -ErrorAction SilentlyContinue
        if (-not $wingetPath) {
            throw "Winget is not installed or not available in PATH"
        }
        
        # Get list of available updates first
        Write-LogMessage "Checking for available updates in $contextName"
        $availableUpdates = Get-AvailableUpdates -Scope $Scope
        
        if ($availableUpdates.Count -gt 0) {
            Write-LogMessage "Found $($availableUpdates.Count) available updates in $contextName"
            
            # Log each app that will be updated
            foreach ($app in $availableUpdates) {
                Write-LogMessage "Available update: $($app.Name) ($($app.Id)) - Current: $($app.Version), Available: $($app.Available)" "INFO"
            }
            
            # Perform the updates
            Write-LogMessage "Starting updates in $contextName"
            if ($Scope) {
                $updateResult = & winget upgrade --all --scope $Scope --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1
            } else {
                $updateResult = & winget upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1
            }
            
            if ($LASTEXITCODE -eq 0) {
                Write-LogMessage "Successfully completed updates in $contextName" "SUCCESS"
                
                # Log successful updates
                foreach ($app in $availableUpdates) {
                    Write-LogMessage "Updated: $($app.Name) ($($app.Id)) from $($app.Version) to $($app.Available)" "SUCCESS"
                }
            } else {
                Write-LogMessage "Updates completed with some issues in $contextName. Exit code: $LASTEXITCODE" "WARNING"
                
                # Try to parse the output to see which updates succeeded/failed
                if ($updateResult) {
                    $resultLines = $updateResult -split "`n"
                    foreach ($line in $resultLines) {
                        if ($line -match "Successfully installed" -or $line -match "Successfully upgraded") {
                            Write-LogMessage "Update result: $line" "SUCCESS"
                        } elseif ($line -match "Failed" -or $line -match "Error") {
                            Write-LogMessage "Update result: $line" "ERROR"
                        }
                    }
                }
            }
        } else {
            Write-LogMessage "No updates available in $contextName" "INFO"
        }
    }
    catch {
        Write-LogMessage "Error updating apps in ${contextName}: $($_.Exception.Message)" "ERROR"
    }
}

# Function to run the update process
function Start-WingetUpdate {
    try {
        Write-LogMessage "=== WinGet Auto-Update Started ===" "INFO"
        Write-LogMessage "Running as user: $env:USERNAME"
        
        # Clean old logs first
        Remove-OldLogs
        
        # Update apps in user context
        Update-WingetApps -Scope "user"
        
        # Update apps in machine/system context (requires admin privileges)
        try {
            Update-WingetApps -Scope "machine"
        }
        catch {
            Write-LogMessage "Could not update machine scope apps - may require administrator privileges" "WARNING"
            Write-LogMessage "Error: $($_.Exception.Message)" "WARNING"
        }
        
        # Update apps without scope to catch any remaining apps
        try {
            Write-LogMessage "Running final update check without scope restriction"
            Update-WingetApps
        }
        catch {
            Write-LogMessage "Could not run unscoped update" "WARNING"
            Write-LogMessage "Error: $($_.Exception.Message)" "WARNING"
        }
        
        Write-LogMessage "=== WinGet Auto-Update Completed ===" "INFO"
        return 0
    }
    catch {
        Write-LogMessage "Fatal error during update process: $($_.Exception.Message)" "ERROR"
        return 1
    }
    finally {
        Write-LogMessage "Script execution finished at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    }
}

# Main execution logic based on parameters
try {
    if ($Install) {
        # Installation mode for Intune deployment
        $exitCode = Install-WingetAutoUpdate
        exit $exitCode
    }
    elseif ($Uninstall) {
        # Uninstallation mode for Intune removal
        $exitCode = Uninstall-WingetAutoUpdate  
        exit $exitCode
    }
    elseif ($RunUpdate) {
        # Update mode - called by scheduled task
        $exitCode = Start-WingetUpdate
        exit $exitCode
    }
    else {
        # Default behavior - install if not already installed, otherwise run update
        if (-not (Test-Path $ScriptPath)) {
            Write-Host "Script not installed. Running installation..."
            $exitCode = Install-WingetAutoUpdate
        } else {
            Write-Host "Script already installed. Running update..."
            $exitCode = Start-WingetUpdate
        }
        exit $exitCode
    }
}
catch {
    Write-Error "Script execution failed: $($_.Exception.Message)"
    exit 1
}

# INTUNE DEPLOYMENT INSTRUCTIONS:
# ===============================
# 1. Upload this script to Intune as a PowerShell script
# 2. Configure the script with these settings:
#    - Run this script using the logged on credentials: No (run as system)
#    - Enforce script signature check: No
#    - Run script in 64-bit PowerShell Host: Yes
# 3. Add script parameter: -Install
# 4. Assign to target devices/groups
# 
# The script will automatically:
# - Install itself to C:\ProgramData\WingetAutoUpdate\
# - Create a scheduled task that runs at user login
# - Update all user and system apps using WinGet
# - Maintain 7 days of update logs
#
# For uninstallation, deploy with parameter: -Uninstall