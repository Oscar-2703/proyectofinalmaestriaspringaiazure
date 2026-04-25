# =========================
# CONFIG
# =========================
$ErrorActionPreference = "Stop"

$RESOURCE_GROUP = "rg-backend"
$LOCATION = "eastus"
$KEYVAULT_NAME = "kvbackend3002"
$ENV_NAME = "env-backend"
$APP_NAME = "backend"
$ACR_NAME = "backendacr1457"
$REPO = "backend"

# Unique tag instead of latest
$IMAGE_TAG = Get-Date -Format "yyyyMMddHHmmss"
$IMAGE = "${ACR_NAME}.azurecr.io/${REPO}:${IMAGE_TAG}"

az login

# =========================
# RESOURCE GROUP (idempotent)
# =========================
az group create --name $RESOURCE_GROUP --location $LOCATION

# =========================
# ACR (idempotent)
# =========================
$acrExists = az acr show `
  --name $ACR_NAME `
  --resource-group $RESOURCE_GROUP `
  --query name -o tsv 2>$null

if (-not $acrExists) {
  Write-Host "Creating ACR..."
  az acr create `
    --name $ACR_NAME `
    --resource-group $RESOURCE_GROUP `
    --sku Basic `
    --admin-enabled false
} else {
  Write-Host "ACR already exists, reusing..."
}

# =========================
# BUILD & PUSH IMAGE
# =========================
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
# CONTAINER APP (idempotent)
# =========================
$appExists = az containerapp show `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --query name -o tsv 2>$null

if (-not $appExists) {
  Write-Host "Creating Container App..."

  az containerapp create `
    --name $APP_NAME `
    --resource-group $RESOURCE_GROUP `
    --environment $ENV_NAME `
    --image "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest" `
    --ingress external `
    --target-port 80 `
    --system-assigned
} else {
  Write-Host "Container App already exists, updating..."
}

# =========================
# GET MANAGED IDENTITY
# =========================
$PRINCIPAL_ID = az containerapp show `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --query identity.principalId -o tsv

az role assignment list `
  --assignee $PRINCIPAL_ID `
  --scope $KV_ID

# =========================
# ASSIGN ROLES (idempotent-ish)
# =========================

# ACR Pull
az role assignment create `
  --assignee $PRINCIPAL_ID `
  --role "AcrPull" `
  --scope $ACR_ID 2>$null

# Key Vault
az role assignment create `
  --assignee $PRINCIPAL_ID `
  --role "Key Vault Secrets User" `
  --scope $KV_ID 2>$null

Start-Sleep -Seconds 120

az containerapp registry set `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --server "$ACR_NAME.azurecr.io" `
  --identity system

# =========================
# UPDATE APP WITH REAL IMAGE + ENV VARS
# =========================
(Get-Content app.yaml) -replace "TAG", $IMAGE_TAG | Set-Content app.yaml

az containerapp update `
  --name $APP_NAME `
  --resource-group $RESOURCE_GROUP `
  --yaml app.yaml

# =========================
# CLEAN OLD IMAGES (KEEP LAST 2)
# =========================
Write-Host "🧹 Cleaning old images (keep last 2)..."

az acr login --name $ACR_NAME

$DIGESTS = az acr manifest list-metadata `
  --registry $ACR_NAME `
  --name $REPO `
  --orderby time_desc `
  --query "[].digest" -o tsv

$TO_DELETE = $DIGESTS | Select-Object -Skip 2

foreach ($DIGEST in $TO_DELETE) {
  Write-Host "Deleting digest: $DIGEST"
  az acr repository delete `
    --name $ACR_NAME `
    --image "$REPO@$DIGEST" `
    --yes
}

Write-Host "✅ DEPLOY COMPLETE (OPTIMIZED)"