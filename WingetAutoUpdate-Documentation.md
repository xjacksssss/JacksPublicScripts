# WinGet Auto-Update Script Documentation

## Overview

The WinGet Auto-Update script is a PowerShell solution designed for automated application updates using Microsoft WinGet. It's specifically built for enterprise deployment through Microsoft Intune and provides self-installation capabilities with comprehensive logging.

## Features

- **Automated Updates**: Updates all available applications using WinGet package manager
- **Dual Context Support**: Updates both user-scoped and machine-scoped applications
- **Self-Installing**: Automatically deploys and configures itself when run via Intune
- **Scheduled Execution**: Creates a scheduled task that runs at user login
- **Comprehensive Logging**: Maintains detailed logs with automatic cleanup
- **Enterprise Ready**: Designed for Microsoft Intune deployment with proper exit codes
- **Silent Operation**: Runs without user interaction or prompts

## Installation Locations

- **Script Location**: `C:\ProgramData\WingetAutoUpdate\WingetAutoUpdate.ps1`
- **Log Directory**: `%LOCALAPPDATA%\WingetAutoUpdate\` (per user)
- **Scheduled Task**: "WinGet Auto Update on Login"

## Script Parameters

| Parameter | Description | Usage |
|-----------|-------------|--------|
| `-Install` | Installs the script and creates scheduled task | For Intune deployment |
| `-Uninstall` | Removes the script and scheduled task | For Intune removal |
| `-RunUpdate` | Executes the update process only | Called by scheduled task |
| *(no parameters)* | Auto-detects: installs if not present, updates if installed | Manual execution |

## Microsoft Intune Deployment

### Prerequisites

- Microsoft Intune subscription
- Target devices with Windows 10/11
- PowerShell execution policy allowing script execution
- WinGet installed on target devices (Windows 11 by default, Windows 10 via Microsoft Store)

### Deployment Steps

1. **Upload Script to Intune**
   - Navigate to **Devices** > **Scripts** > **PowerShell scripts**
   - Click **Add** and select **Windows 10 and later**
   - Upload `WingetAutoUpdate.ps1`

2. **Configure Script Settings**
   ```
   Name: WinGet Auto-Update Deployment
   Description: Automatically updates applications using WinGet on user login
   Script settings:
   ├─ Run this script using logged on credentials: No
   ├─ Enforce script signature check: No
   ├─ Run script in 64-bit PowerShell Host: Yes
   └─ Script parameters: -Install
   ```

3. **Assignment**
   - Assign to target device groups or users
   - Set assignment type to **Required** for automatic deployment

4. **Monitoring**
   - Monitor deployment status in Intune admin center
   - Check device compliance and script execution results

### Uninstallation

To remove the script:
1. Create a new script deployment with parameter `-Uninstall`
2. Assign to the same groups as the original installation
3. The script will remove itself and the scheduled task

## Logging System

### Log Structure

- **File Format**: `winget-update-YYYY-MM-DD.log`
- **Location**: `%LOCALAPPDATA%\WingetAutoUpdate\`
- **Retention**: 7 days (automatic cleanup)
- **Format**: `[TIMESTAMP] [LEVEL] MESSAGE`

### Log Levels

- **INFO**: General information and status updates
- **SUCCESS**: Successful operations
- **WARNING**: Non-critical issues that don't prevent execution
- **ERROR**: Critical errors that may affect functionality

### Sample Log Entry

```
[2024-01-15 09:30:15] [INFO] === WinGet Auto-Update Started ===
[2024-01-15 09:30:15] [INFO] Running as user: john.doe
[2024-01-15 09:30:16] [INFO] Cleaned up log files older than 7 days
[2024-01-15 09:30:16] [INFO] Starting winget update for user context
[2024-01-15 09:30:20] [SUCCESS] Successfully completed updates in user context
[2024-01-15 09:30:21] [WARNING] Could not update machine scope apps - may require administrator privileges
[2024-01-15 09:30:21] [INFO] === WinGet Auto-Update Completed ===
```

## Scheduled Task Details

### Task Configuration

- **Name**: "WinGet Auto Update on Login"
- **Trigger**: At user logon (any user)
- **Action**: Execute PowerShell with the installed script
- **Security**: Runs with user privileges
- **Settings**: 
  - Allow start if on batteries
  - Don't stop if going on batteries
  - Start when available
  - Don't stop on idle end

### Task Command

```powershell
PowerShell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\ProgramData\WingetAutoUpdate\WingetAutoUpdate.ps1" -RunUpdate
```

## Update Process Flow

1. **Trigger**: User logs into Windows
2. **Scheduled Task**: Executes the script with `-RunUpdate` parameter
3. **Log Initialization**: Creates daily log file and cleans old logs
4. **User Context Update**: Updates applications installed for the current user
5. **System Context Update**: Attempts to update system-wide applications
6. **Completion**: Logs completion status and timestamp

## Troubleshooting

### Common Issues

#### WinGet Not Available

**Symptoms**: Script logs "Winget is not installed or not available in PATH"

**Solutions**:
- Ensure WinGet is installed (built-in on Windows 11, install from Microsoft Store on Windows 10)
- Check if Windows Package Manager is enabled in Windows features
- Verify user has access to WinGet command

#### Permissions Issues

**Symptoms**: Machine scope updates fail with permission errors

**Solutions**:
- Machine scope updates require administrator privileges
- This is expected behavior; user scope updates will still function
- Consider running machine updates separately with elevated privileges

#### Script Not Executing

**Symptoms**: No logs created or scheduled task doesn't run

**Solutions**:
- Check PowerShell execution policy: `Get-ExecutionPolicy`
- Verify scheduled task exists: `Get-ScheduledTask -TaskName "WinGet Auto Update on Login"`
- Check task history in Task Scheduler for error details
- Ensure script file exists at installation path

#### Log Files Not Created

**Symptoms**: Script runs but no log files appear

**Solutions**:
- Check if `%LOCALAPPDATA%` is accessible
- Verify user has write permissions to the log directory
- Run script manually to test logging functionality

### Manual Testing

#### Test Installation
```powershell
# Run as administrator
.\WingetAutoUpdate.ps1 -Install
```

#### Test Update Process
```powershell
# Run as regular user
.\WingetAutoUpdate.ps1 -RunUpdate
```

#### Check Scheduled Task
```powershell
Get-ScheduledTask -TaskName "WinGet Auto Update on Login" | Format-List
```

#### View Recent Logs
```powershell
Get-ChildItem "$env:LOCALAPPDATA\WingetAutoUpdate\*.log" | Sort-Object CreationTime -Descending | Select-Object -First 1 | Get-Content -Tail 20
```

## Security Considerations

- Script runs with user privileges, not elevated
- No credentials or sensitive data are stored
- Logs are stored in user-specific directories
- Uses built-in Windows Task Scheduler for execution
- Follows PowerShell execution policy settings

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2024-01-15 | Initial release with basic update functionality |
| 2.0 | 2024-01-15 | Added Intune self-deployment capabilities |

## Support

For issues or questions:
- Check the troubleshooting section above
- Review logs in `%LOCALAPPDATA%\WingetAutoUpdate\`
- Verify WinGet functionality manually: `winget list`
- Test scheduled task execution in Task Scheduler

## License

This script is provided as-is for educational and enterprise use. Modify and distribute according to your organization's policies.