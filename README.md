# Cyber Essentials+ Compliance Checker

A comprehensive PowerShell script for automated Cyber Essentials+ compliance assessment and reporting.

## Overview

This tool performs automated security assessments across all major Cyber Essentials+ control areas, generating detailed compliance reports with actionable recommendations. Perfect for organizations preparing for CE+ certification or maintaining ongoing compliance.

## Features

### 🔒 Complete Security Assessment
- **Windows Updates**: Service status, pending updates, automatic update configuration
- **Application Updates**: Winget-based update detection for all installed software
- **Firewall Configuration**: Windows Firewall and third-party firewall detection
- **Antivirus Protection**: Windows Defender and third-party antivirus verification
- **User Access Controls**: UAC, admin accounts, password policies
- **Secure Configuration**: RDP, SmartScreen, services, BitLocker, network shares
- **Network Security**: Network profiles and port exposure analysis

### 📋 Unsupported Software Detection
- **Visual C++ Redistributables**: Identifies versions older than 2015 (2005-2013)
- **.NET Framework**: Flags unsupported framework versions
- **.NET Core**: Detects outdated .NET Core/5+ installations
- **Automated Cleanup**: Provides exact removal commands and procedures

### 📊 Comprehensive Reporting
- **Real-time Console Output**: Color-coded pass/fail results with detailed information
- **Automated Report Generation**: Timestamped compliance reports saved to file
- **Notepad Integration**: Automatically opens reports for immediate review
- **CE+ Documentation**: Report format suitable for certification evidence

## Requirements

- **Windows 10/11** or **Windows Server 2016+**
- **PowerShell 5.1+** (PowerShell 7+ recommended)
- **Administrator Privileges** (required for system-level checks)
- **Internet Connection** (for winget installation and updates)

## Quick Start

### Remote Execution (No Download Required)

Run directly from GitHub without downloading:

```powershell
# Basic execution with default settings
iex (irm "https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1")

# With detailed output
iex "& {$(irm 'https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1')} -Detailed"

# Skip winget for faster execution
iex "& {$(irm 'https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1')} -SkipWinget"

# Multiple parameters
iex "& {$(irm 'https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1')} -Detailed -SkipWinget"
```

> **⚠️ Security Note**: Only run scripts from trusted sources. Review the script content before execution in production environments.

### Local Usage (After Download)
```powershell
# Download and run the script locally
.\CyberEssentialsPlus-Check.ps1
```

### Advanced Usage
```powershell
# Detailed output with verbose information
.\CyberEssentialsPlus-Check.ps1 -Detailed

# Skip winget checks for faster execution
.\CyberEssentialsPlus-Check.ps1 -SkipWinget

# Custom report location
.\CyberEssentialsPlus-Check.ps1 -OutputPath "C:\Reports\CE+_Compliance.txt"

# Combination of options
.\CyberEssentialsPlus-Check.ps1 -Detailed -SkipWinget -OutputPath "C:\Audit\Report.txt"
```

## Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `-Detailed` | Switch | Shows verbose output including update lists and specific recommendations |
| `-SkipWinget` | Switch | Bypasses winget installation and application update checks (faster execution) |
| `-OutputPath` | String | Custom path for the compliance report file (default: timestamped filename) |

## Report Structure

The generated reports include:

### 📈 Executive Summary
- Total security checks performed
- Pass/fail statistics
- Overall compliance percentage
- Risk assessment

### 🔍 Detailed Findings
- Individual check results with explanations
- Available software updates
- Unsupported software requiring removal
- Security configuration issues

### 🛠️ Remediation Guidance
- Step-by-step fix instructions
- PowerShell commands for bulk operations
- Links to official documentation
- Priority recommendations

## Winget Integration

The script includes sophisticated winget handling:

### Automatic Installation
- Downloads and installs winget if not present
- Handles administrator context registration
- Multiple fallback installation methods
- Comprehensive error handling

### Application Update Detection
- Scans all installed software for available updates
- Identifies critical security applications
- Provides detailed update information
- Generates actionable update lists

### Unsupported Software Removal
- Detects legacy Visual C++ redistributables (2005-2013)
- Identifies outdated .NET Framework versions
- Provides exact removal commands
- Prioritizes security-critical removals

## Troubleshooting

## One-Liner Execution

For quick compliance checks, use these one-liners:

### Standard Compliance Check
```powershell
# Replace [USERNAME] and [REPOSITORY] with actual GitHub details
iex (irm "https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1")
```

### Quick Check (Skip Winget)
```powershell
iex "& {$(irm 'https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1')} -SkipWinget"
```

### Detailed Audit
```powershell
iex "& {$(irm 'https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1')} -Detailed"
```

### PowerShell Execution Policy

If you get execution policy errors:

```powershell
# Temporarily allow remote scripts (run as Administrator)
Set-ExecutionPolicy Bypass -Scope Process -Force; iex (irm "https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1")

# Or set for current user permanently
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
```

### Alternative Methods

If `iex` is blocked in your environment:

```powershell
# Method 1: Download then execute
$script = irm "https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1"
Invoke-Expression $script

# Method 2: Save to temp file then run
irm "https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1" -OutFile "$env:TEMP\CE-Check.ps1"
& "$env:TEMP\CE-Check.ps1" -Detailed
Remove-Item "$env:TEMP\CE-Check.ps1" -Force
```

### Common Issues

#### TLS/SSL Issues
```powershell
# Force TLS 1.2 for older PowerShell versions
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
iex (irm "https://raw.githubusercontent.com/xjacksssss/JacksPublicScripts/refs/heads/master/CE/CyberEssentialsPlus-Check.ps1")
```

#### Winget Installation Fails
```powershell
# Set execution policy
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser

# Manual winget installation
Install-Script -Name winget-install -Force
winget-install
```

#### Script Execution Blocked
```powershell
# Check execution policy
Get-ExecutionPolicy

# Allow script execution
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

#### Administrator Context Issues
```powershell
# Re-register winget for admin context
Add-AppxPackage -DisableDevelopmentMode -Register "C:\Program Files\WindowsApps\Microsoft.Winget.Source*\AppXManifest.xml"
```

### Getting Help

- **Parameter Help**: `Get-Help .\CyberEssentialsPlus-Check.ps1 -Full`
- **Verbose Logging**: Use the `-Detailed` parameter for troubleshooting
- **Skip Problematic Components**: Use `-SkipWinget` if winget causes issues

## Cyber Essentials+ Controls Coverage

| Control Area | Coverage | Details |
|--------------|----------|---------|
| **Boundary Security** | ✅ Complete | Firewall configuration, network profiles, port exposure |
| **Secure Configuration** | ✅ Complete | OS hardening, services, RDP, SmartScreen, BitLocker |
| **Access Control** | ✅ Complete | UAC, user accounts, admin privileges, password policies |
| **Malware Protection** | ✅ Complete | Windows Defender, third-party antivirus, real-time protection |
| **Patch Management** | ✅ Complete | Windows Updates, application updates, unsupported software |



## Security Considerations

- **Administrator Rights**: Required for comprehensive system assessment
- **Network Activity**: Script may download winget installer and check for updates
- **Local Files**: Creates temporary files during winget installation
- **Registry Access**: Reads system configuration from Windows Registry
- **No Data Transmission**: All checks are performed locally; no data sent externally

## License

This tool is provided for internal organizational use in achieving Cyber Essentials+ compliance. Ensure compliance with your organization's security policies and procedures when using this script.

---

**⚠️ Important**: This script is designed to assist with CE+ compliance preparation but does not guarantee certification. Always consult official CE+ guidance and consider professional security assessment services for critical environments.