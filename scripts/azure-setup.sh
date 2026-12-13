#!/usr/bin/env bash
# Provisions Azure VM (B2s, Ubuntu 22.04) + ACR for alpha-signal-reminder.
# Run once: bash scripts/azure-setup.sh
# Prerequisites: az CLI installed, logged in (az login)

set -euo pipefail

RESOURCE_GROUP="alpha-signal-rg"
LOCATION="southeastasia"
VM_NAME="alpha-signal-vm"
ACR_NAME="alphasignalacr${RANDOM}"
VM_SIZE="Standard_B2s"
ADMIN_USER="azureuser"
SSH_KEY_PATH="$HOME/.ssh/alpha_signal_vm"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Creating resource group: $RESOURCE_GROUP"
az group create --name "$RESOURCE_GROUP" --location "$LOCATION" --output none

echo "==> Creating Azure Container Registry: $ACR_NAME"
az acr create \
  --resource-group "$RESOURCE_GROUP" \
  --name "$ACR_NAME" \
  --sku Basic \
  --admin-enabled true \
  --output none

echo "==> Generating SSH key pair"
if [ ! -f "$SSH_KEY_PATH" ]; then
  ssh-keygen -t rsa -b 4096 -f "$SSH_KEY_PATH" -N "" -C "alpha-signal-vm"
  echo "    SSH key saved to $SSH_KEY_PATH"
else
  echo "    Existing key found at $SSH_KEY_PATH"
fi

echo "==> Creating VM: $VM_NAME ($VM_SIZE)"
az vm create \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --size "$VM_SIZE" \
  --image Ubuntu2204 \
  --admin-username "$ADMIN_USER" \
  --ssh-key-value "${SSH_KEY_PATH}.pub" \
  --custom-data "$SCRIPT_DIR/cloud-init.yml" \
  --public-ip-sku Standard \
  --output none

echo "==> Opening port 3000"
az vm open-port \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --port 3000 \
  --priority 900 \
  --output none

echo "==> Fetching outputs"
VM_IP=$(az vm show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --show-details \
  --query publicIps \
  --output tsv)

ACR_SERVER=$(az acr show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$ACR_NAME" \
  --query loginServer \
  --output tsv)

ACR_PASSWORD=$(az acr credential show \
  --name "$ACR_NAME" \
  --query "passwords[0].value" \
  --output tsv)

SSH_PRIVATE_KEY=$(cat "$SSH_KEY_PATH")

echo ""
echo "============================================================"
echo "  SETUP COMPLETE — add these as GitHub repository secrets:"
echo "============================================================"
echo ""
echo "VM_HOST=$VM_IP"
echo "VM_USER=$ADMIN_USER"
echo "ACR_LOGIN_SERVER=$ACR_SERVER"
echo "ACR_USERNAME=$ACR_NAME"
echo "ACR_PASSWORD=$ACR_PASSWORD"
echo ""
echo "For VM_SSH_KEY, run:"
echo "  cat $SSH_KEY_PATH"
echo ""
echo "============================================================"
echo "  NEXT: copy your config files to the VM"
echo "============================================================"
echo ""
echo "  scp -i $SSH_KEY_PATH callers.json sources.json .env $ADMIN_USER@$VM_IP:/opt/alpha-signal/"
echo ""
echo "  Then SSH in and verify Docker is running:"
echo "  ssh -i $SSH_KEY_PATH $ADMIN_USER@$VM_IP"
echo "  docker info"
echo "============================================================"
