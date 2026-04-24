# =========================
# KEY VAULT don't work just deploy with values harcoded but don't commit to Git for now!!!
# =========================
$ErrorActionPreference = "Stop"

# =========================
# CONFIG
# =========================
$RESOURCE_GROUP = "rg-backend"
$LOCATION = "eastus"
$KEYVAULT_NAME = "kvbackend3002"
$ENV_NAME = "env-backend"
$APP_NAME = "backend"

az login

# =========================
# RESOURCE GROUP
# =========================
az group create --name $RESOURCE_GROUP --location $LOCATION

# =========================
# ACR
# =========================
$ACR_NAME = "backendacr$((Get-Random -Maximum 9999))"

az acr create `
  --name $ACR_NAME `
  --resource-group $RESOURCE_GROUP `
  --sku Basic `
  --admin-enabled false

# =========================
# BUILD & PUSH IMAGE
# =========================
$IMAGE = "$ACR_NAME.azurecr.io/backend:latest"

docker build -t $IMAGE .
az acr login --name $ACR_NAME
docker push $IMAGE

# =========================
# GET IDS
# =========================
$ACR_ID = az acr show `
  --name $ACR_NAME `
  --resource-group $RESOURCE_GROUP `
  --query id -o tsv

$KV_ID = az keyvault show `
  --name $KEYVAULT_NAME `
  --query id -o tsv

# =========================
# CREATE CONTAINER APP (FIRST WITHOUT IMAGE!)
# =========================
az containerapp create `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --environment $ENV_NAME `
  --image "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest" `
  --ingress external `
  --target-port 80 `
  --system-assigned

# =========================
# GET MANAGED IDENTITY
# =========================
$PRINCIPAL_ID = az containerapp show `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --query identity.principalId -o tsv

# =========================
# ASSIGN ROLES BEFORE REAL DEPLOY
# =========================

# ACR Pull
az role assignment create `
  --assignee $PRINCIPAL_ID `
  --role "AcrPull" `
  --scope $ACR_ID

# Key Vault
az role assignment create `
  --assignee $PRINCIPAL_ID `
  --role "Key Vault Secrets User" `
  --scope $KV_ID

Start-Sleep -Seconds 30

# =========================
# UPDATE APP WITH REAL IMAGE + ENV VARS
# =========================
az containerapp update `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --image $IMAGE `
  --set-env-vars `
    SPRING_DATA_MONGODB_ATLAS_URI='@Microsoft.KeyVault(VaultName=kvbackend3002;SecretName=MONGODB-ATLAS-URI2)' `
    SPRING_AI_AZURE_OPENAI_API_KEY='@Microsoft.KeyVault(VaultName=kvbackend3002;SecretName=OPENAI-KEY2)' `
    SPRING_AI_AZURE_OPENAI_ENDPOINT='https://proyectomaestriaa.openai.azure.com/' `
  --target-port 8080

Write-Host "DEPLOY COMPLETE (FULLY FIXED)"
# =========================
# KEY VAULT don't work just deploy with values harcoded but don't commit to Git for now!!!
# =========================