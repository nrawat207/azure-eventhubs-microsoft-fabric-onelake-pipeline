@description('Azure region for the capacity.')
param location string

@description('Name of the Fabric capacity. Lowercase letters and digits, 3-63 chars.')
param capacityName string

@description('Fabric SKU name. F2 for dev, F8 or larger for prod.')
@allowed([
  'F2'
  'F4'
  'F8'
  'F16'
  'F32'
  'F64'
])
param skuName string = 'F2'

@description('Entra ID object IDs or UPNs that administer the capacity.')
param administrators array

@description('Tags applied to the resource.')
param tags object = {}

resource capacity 'Microsoft.Fabric/capacities@2023-11-01' = {
  name: capacityName
  location: location
  tags: tags
  sku: {
    name: skuName
    tier: 'Fabric'
  }
  properties: {
    administration: {
      members: administrators
    }
  }
}

@description('Resource ID of the Fabric capacity.')
output capacityId string = capacity.id
