# Return only active physical WLAN interfaces. No SSID, VPN or default route required.
$ErrorActionPreference = 'Stop'
$rows = foreach ($nic in Get-NetAdapter -Physical | Where-Object {
    $_.Status -eq 'Up' -and $_.NdisPhysicalMedium -in @(1,9)
}) {
    $route = Get-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Sort-Object RouteMetric | Select-Object -First 1
    foreach ($ip in Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue) {
        if ($ip.AddressState -eq 'Preferred' -and !$ip.SkipAsSource -and $ip.PrefixLength -in (1..31)) {
            [pscustomobject]@{ip=$ip.IPAddress;prefix=[int]$ip.PrefixLength;index=$nic.ifIndex
                gateway=$route.NextHop;metric=if($route){$route.RouteMetric+$route.InterfaceMetric}else{999999}}
        }
    }
}
ConvertTo-Json -InputObject @($rows | Sort-Object metric,index) -Compress
