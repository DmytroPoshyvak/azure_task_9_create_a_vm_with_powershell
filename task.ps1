
$ErrorActionPreference = "Stop"

# Configuration
$location = "denmarkeast"
$resourceGroupName = "mate-azure-task-9"

$networkSecurityGroupName = "defaultnsg"
$virtualNetworkName = "vnet"
$subnetName = "default"

$vnetAddressPrefix = "10.0.0.0/16"
$subnetAddressPrefix = "10.0.0.0/24"

$publicIpAddressName = "linuxboxpip"
$sshKeyName = "linuxboxsshkey"

$vmName = "matebox"
$vmSize = "Standard_B1s"
$adminUsername = "azureuser"

# Read SSH public key
$sshKeyPath = "$HOME/.ssh/azure_mate.pub"

if (-not (Test-Path $sshKeyPath)) {
    throw "SSH public key not found: $sshKeyPath"
}

$sshKeyPublicKey = (Get-Content -Path $sshKeyPath -Raw).Trim()

Write-Host "Creating resource group..."

New-AzResourceGroup `
    -Name $resourceGroupName `
    -Location $location

Write-Host "Creating Network Security Group..."

$nsgRuleSSH = New-AzNetworkSecurityRuleConfig `
    -Name "SSH" `
    -Protocol Tcp `
    -Direction Inbound `
    -Priority 1001 `
    -SourceAddressPrefix "*" `
    -SourcePortRange "*" `
    -DestinationAddressPrefix "*" `
    -DestinationPortRange 22 `
    -Access Allow

$nsgRuleApp = New-AzNetworkSecurityRuleConfig `
    -Name "App" `
    -Protocol Tcp `
    -Direction Inbound `
    -Priority 1002 `
    -SourceAddressPrefix "*" `
    -SourcePortRange "*" `
    -DestinationAddressPrefix "*" `
    -DestinationPortRange 8080 `
    -Access Allow

$nsg = New-AzNetworkSecurityGroup `
    -Name $networkSecurityGroupName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -SecurityRules $nsgRuleSSH, $nsgRuleApp

Write-Host "Creating Virtual Network and Subnet..."

$subnetConfig = New-AzVirtualNetworkSubnetConfig `
    -Name $subnetName `
    -AddressPrefix $subnetAddressPrefix

$vnet = New-AzVirtualNetwork `
    -Name $virtualNetworkName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AddressPrefix $vnetAddressPrefix `
    -Subnet $subnetConfig

Write-Host "Creating Public IP..."

$dnsLabel = "task9vm$((Get-Random -Minimum 10000 -Maximum 99999))"

$publicIp = New-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AllocationMethod Static `
    -DomainNameLabel $dnsLabel

Write-Host "Creating SSH Key Resource..."

New-AzSshKey `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -Name $sshKeyName `
    -PublicKey $sshKeyPublicKey

Write-Host "Creating Network Interface..."

$nic = New-AzNetworkInterface `
    -Name "$vmName-nic" `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -SubnetId $vnet.Subnets[0].Id `
    -PublicIpAddressId $publicIp.Id `
    -NetworkSecurityGroupId $nsg.Id

Write-Host "Preparing Virtual Machine configuration..."

$temporaryPassword = ConvertTo-SecureString `
    (New-Guid).Guid `
    -AsPlainText `
    -Force

$credential = New-Object System.Management.Automation.PSCredential(
    $adminUsername,
    $temporaryPassword
)

$vmConfig = New-AzVMConfig `
    -VMName $vmName `
    -VMSize $vmSize

$vmConfig = Set-AzVMOperatingSystem `
    -VM $vmConfig `
    -Linux `
    -ComputerName $vmName `
    -Credential $credential `
    -DisablePasswordAuthentication

$vmConfig = Set-AzVMSourceImage `
    -VM $vmConfig `
    -PublisherName "Canonical" `
    -Offer "0001-com-ubuntu-server-jammy" `
    -Skus "22_04-lts-gen2" `
    -Version "latest"

$vmConfig = Add-AzVMNetworkInterface `
    -VM $vmConfig `
    -Id $nic.Id

Write-Host "Creating Virtual Machine..."

New-AzVM `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -VM $vmConfig `
    -SshKeyName $sshKeyName

Write-Host "Verifying Virtual Machine..."

$createdVM = Get-AzVM `
    -ResourceGroupName $resourceGroupName `
    -Name $vmName

$createdPublicIp = Get-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName

Write-Host ""
Write-Host "VM DEPLOYMENT COMPLETED!"
Write-Host "VM: $($createdVM.Name)"
Write-Host "Location: $($createdVM.Location)"
Write-Host "Size: $($createdVM.HardwareProfile.VmSize)"
Write-Host "Public IP: $($createdPublicIp.IpAddress)"
Write-Host "DNS: $($createdPublicIp.DnsSettings.Fqdn)"
Write-Host ""
Write-Host "SSH command:"
Write-Host "ssh -i ~/.ssh/azure_mate $adminUsername@$($createdPublicIp.IpAddress)"
