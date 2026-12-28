#Requires -RunAsAdministrator
[CmdletBinding()]
param([Parameter(Mandatory)][string]$PythonPath)
$ErrorActionPreference='Stop'
$group='FreshGuard-Project-LAN-8443'
$name="$group-Wifi"
$oldNames=@("$group-Scope","$group-Phones")
$program=(Resolve-Path -LiteralPath $PythonPath).Path
if ((Split-Path -Leaf $program) -ne 'python.exe') {throw 'Expected gateway Python executable'}
$wifi=@(Get-NetAdapter -Physical | Where-Object { $_.NdisPhysicalMedium -in @(1,9) } |
    Select-Object -ExpandProperty Name)
if (!$wifi.Count) {throw 'No physical WLAN adapter'}
$rules=@(Get-NetFirewallRule -Group $group -ErrorAction SilentlyContinue)
$legacy=@($rules | Where-Object { $_.Name -in $oldNames -and $_.Enabled -eq 'True' })
$created=$false
try {
    if ($name -notin $rules.Name) {
        $params=@{Name=$name; Group=$group; DisplayName='Fresh Guard - local Wi-Fi HTTPS'
            Profile='Any'; InterfaceAlias=$wifi; InterfaceType='Wireless'; Program=$program
            Direction='Inbound'; Action='Allow'; Protocol='TCP'; LocalPort=8443
            Enabled='True'; RemoteAddress='LocalSubnet4'; EdgeTraversalPolicy='Block'}
        New-NetFirewallRule @params | Out-Null
        $created=$true
    }
    $rule=Get-NetFirewallRule -Name $name -PolicyStore ActiveStore
    $ports=$rule | Get-NetFirewallPortFilter
    $addresses=$rule | Get-NetFirewallAddressFilter
    if ($rule.Enabled -ne 'True' -or $rule.Profile -ne 'Any' -or $rule.Action -ne 'Allow' -or
        $rule.Direction -ne 'Inbound' -or $ports.Protocol -ne 'TCP' -or ($ports.LocalPort -join ',') -ne '8443' -or
        ($addresses.RemoteAddress -join ',') -ne 'LocalSubnet4' -or
        ($rule | Get-NetFirewallApplicationFilter).Program -ne $program -or
        ($rule | Get-NetFirewallInterfaceTypeFilter).InterfaceType -ne 'Wireless' -or
        (Compare-Object $wifi @(($rule | Get-NetFirewallInterfaceFilter).InterfaceAlias))) {
        throw 'Unexpected dynamic rule'
    }
    foreach ($existing in $legacy) { $existing | Disable-NetFirewallRule }
} catch {
    foreach ($existing in $legacy) { $existing | Enable-NetFirewallRule }
    if ($created) {Remove-NetFirewallRule -Name $name}
    throw
}
