<#
.SYNOPSIS
    Exports all FullAccess, SendAs, and SendOnBehalf mailbox delegations from Exchange Online to a CSV report.

.DESCRIPTION
    Connects to Exchange Online (or uses an existing session), scans all UserMailbox and SharedMailbox objects,
    filters out default system accounts (NT AUTHORITY\SELF and SIDs), and exports a clean CSV report.

.EXAMPLE
    .\Audit-MailboxDelegations.ps1 -OutputPath "C:\Temp\MailboxDelegations_Report.csv"
#>

[CmdletBinding()]
param (
    [string]$OutputPath = ".\MailboxDelegations_$(Get-Date -Format 'yyyyMMdd_HHmm').csv"
)

# Ensure ExchangeOnlineManagement module is loaded and connected
if (-not (Get-ConnectionInformation)) {
    Write-Host "No active Exchange Online session found. Connecting..." -ForegroundColor Cyan
    Connect-ExchangeOnline -ShowBanner:$false
}

Write-Host "Fetching mailboxes..." -ForegroundColor Cyan
$Mailboxes = Get-EXOMailbox -ResultSize Unlimited -RecipientTypeDetails UserMailbox, SharedMailbox -Properties GrantSendOnBehalfTo

$Results = [System.Collections.Generic.List[PSCustomObject]]::new()
$Total = $Mailboxes.Count
$Index = 0

foreach ($Mailbox in $Mailboxes) {
    $Index++
    Write-Progress -Activity "Auditing Mailbox Delegations" -Status "Processing $($Mailbox.PrimarySmtpAddress) ($Index of $Total)" -PercentComplete (($Index / $Total) * 100)

    # 1. FullAccess Permissions
    $FullAccess = Get-EXOMailboxPermission -Identity $Mailbox.Identity |
        Where-Object {
            $_.AccessRights -contains "FullAccess" -and
            $_.IsInherited -eq $false -and
            $_.User -notlike "NT AUTHORITY\SELF" -and
            $_.User -notlike "S-1-5-*"
        }

    foreach ($Perm in $FullAccess) {
        $Results.Add([PSCustomObject]@{
            MailboxName        = $Mailbox.DisplayName
            PrimarySmtpAddress = $Mailbox.PrimarySmtpAddress
            RecipientType      = $Mailbox.RecipientTypeDetails
            PermissionType     = "FullAccess"
            Delegate           = $Perm.User
        })
    }

    # 2. SendAs Permissions
    $SendAs = Get-EXORecipientPermission -Identity $Mailbox.Identity |
        Where-Object {
            $_.AccessRights -contains "SendAs" -and
            $_.Trustee -notlike "NT AUTHORITY\SELF" -and
            $_.Trustee -notlike "S-1-5-*"
        }

    foreach ($Perm in $SendAs) {
        $Results.Add([PSCustomObject]@{
            MailboxName        = $Mailbox.DisplayName
            PrimarySmtpAddress = $Mailbox.PrimarySmtpAddress
            RecipientType      = $Mailbox.RecipientTypeDetails
            PermissionType     = "SendAs"
            Delegate           = $Perm.Trustee
        })
    }

    # 3. SendOnBehalf Permissions
    if ($Mailbox.GrantSendOnBehalfTo) {
        foreach ($Delegate in $Mailbox.GrantSendOnBehalfTo) {
            $Results.Add([PSCustomObject]@{
                MailboxName        = $Mailbox.DisplayName
                PrimarySmtpAddress = $Mailbox.PrimarySmtpAddress
                RecipientType      = $Mailbox.RecipientTypeDetails
                PermissionType     = "SendOnBehalf"
                Delegate           = $Delegate
            })
        }
    }
}

Write-Progress -Activity "Auditing Mailbox Delegations" -Completed

if ($Results.Count -gt 0) {
    $Results | Export-Csv -Path $OutputPath -NoTypeInformation -Encoding UTF8
    Write-Host "Audit complete. Exported $($Results.Count) delegation entries to: $OutputPath" -ForegroundColor Green
} else {
    Write-Host "Audit complete. No custom mailbox delegations found." -ForegroundColor Yellow
}
