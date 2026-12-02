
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
$sshKeyPath = Join-Path $HOME ".ssh/azure_mate.pub"

if (-not (Test-Path $sshKeyPath)) {
    throw "SSH public key not found: $sshKeyPath"
}

$sshKeyPublicKey = (Get-Content -Path $sshKeyPath -Raw).Trim()

# Create Resource Group
Write-Host "Creating resource group..."

New-AzResourceGroup `
    -Name $resourceGroupName `
    -Location $location

# Create Network Security Group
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

# Create Virtual Network and Subnet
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

# Create Public IP
Write-Host "Creating Public IP..."

$dnsLabel = "task9vm$(Get-Random -Minimum 10000 -Maximum 99999)"

$publicIp = New-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AllocationMethod Static `
    -DomainNameLabel $dnsLabel

# Create SSH Key Resource
Write-Host "Creating SSH Key Resource..."

New-AzSshKey `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -Name $sshKeyName `
    -PublicKey $sshKeyPublicKey

# Prepare VM credentials
Write-Host "Preparing Virtual Machine credentials..."

$temporaryPassword = ConvertTo-SecureString `
    (New-Guid).Guid `
    -AsPlainText `
    -Force

$credential = New-Object System.Management.Automation.PSCredential(
    $adminUsername,
    $temporaryPassword
)

# Create Virtual Machine using Ubuntu2204 alias
Write-Host "Creating Virtual Machine..."

New-AzVM `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -Name $vmName `
    -Credential $credential `
    -Image "Ubuntu2204" `
    -Size $vmSize `
    -VirtualNetworkName $virtualNetworkName `
    -SubnetName $subnetName `
    -SecurityGroupName $networkSecurityGroupName `
    -PublicIpAddressName $publicIpAddressName `
    -DomainNameLabel $dnsLabel `
    -SshKeyName $sshKeyName

# Verify Virtual Machine
Write-Host "Verifying Virtual Machine..."

$createdVM = Get-AzVM `
    -ResourceGroupName $resourceGroupName `
    -Name $vmName

$createdVMStatus = Get-AzVM `
    -ResourceGroupName $resourceGroupName `
    -Name $vmName `
    -Status

$createdPublicIp = Get-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName

Write-Host ""
Write-Host "VM DEPLOYMENT COMPLETED!"
Write-Host "VM: $($createdVM.Name)"
Write-Host "Location: $($createdVM.Location)"
Write-Host "Size: $($createdVM.HardwareProfile.VmSize)"
Write-Host "Power State: $($createdVMStatus.Statuses[-1].DisplayStatus)"
Write-Host "Public IP: $($createdPublicIp.IpAddress)"
Write-Host "DNS: $($createdPublicIp.DnsSettings.Fqdn)"
Write-Host ""
Write-Host "ssh -i ~/.ssh/azure_mate $adminUsername@$($createdPublicIp.IpAddress)"
