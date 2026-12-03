# Generic review template. Replace all REPLACE_* values before terraform init.
subscription_id      = "REPLACE_GATEWAY_SUBSCRIPTION_ID"
resource_group_name  = "REPLACE_STATE_RESOURCE_GROUP"
storage_account_name = "REPLACE_STATE_STORAGE_ACCOUNT"
container_name       = "tfstate"
key                  = "ai-gateway/dev.tfstate"
use_azuread_auth     = true
