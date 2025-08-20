terraform {
    required_providers {
        azurerm = {
            source = "hashicorp/azurerm"
            version = "2.46.0"
        }
    }
}

    provider "azurerm" {
  features {}

  subscription_id   = "*********"
  client_id         = "*********"
  client_secret     = "*********"
  tenant_id         = "*********"

}

resource "azurerm_resource_group" "myrg" {
  name     = "rg-appservice-sqlmi"
  location = "East US"
}

resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-appservice-sqlmi"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.myrg.location
  resource_group_name = azurerm_resource_group.myrg.name
}

resource "azurerm_subnet" "subnet_sqlmi" {
  name                 = "subnet-sqlmi"
  resource_group_name  = azurerm_resource_group.myrg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "subnet_appsvc" {
  name                 = "subnet-appsvc"
  resource_group_name  = azurerm_resource_group.myrg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.2.0/24"]
  service_endpoints    = ["Microsoft.Web"]
}

resource "azurerm_sql_managed_instance" "sqlmi" {
  name                         = "sqlmi-demo-instance"
  resource_group_name          = azurerm_resource_group.rg.name
  location                     = azurerm_resource_group.rg.location
  subnet_id                    = azurerm_subnet.subnet_sqlmi.id
  administrator_login          = "sqladminuser"
  administrator_login_password = "************"
  license_type                 = "LicenseIncluded"
  sku_name                     = "GP_Gen5"
  storage_size_in_gb           = 64
  vcores                       = 4
  timezone_id                  = "UTC"
}

resource "azurerm_app_service_plan" "asp" {
  name                = "asp-linux-plan"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.myrg.name
  kind                = "Linux"
  reserved            = true

  sku {
    tier = "PremiumV2"
    size = "P1v2"
  }
}

resource "azurerm_app_service" "app" {
  name                = "myapp-service"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.myrg.name
  app_service_plan_id = azurerm_app_service_plan.asp.id

  site_config {
    linux_fx_version = "DOTNETCORE|6.0"
  }

  app_settings = {
    "WEBSITE_RUN_FROM_PACKAGE" = "0"
    "ConnectionStrings__DefaultConnection" = "Server=tcp:${azurerm_sql_managed_instance.sqlmi.fqdn},1433;Initial Catalog=master;Persist Security Info=False;User ID=sqladminuser;Password=YourP@ssw0rd1234!;MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  }

  depends_on = [azurerm_sql_managed_instance.sqlmi]
}

resource "azurerm_app_service_virtual_network_swift_connection" "vnet_integration" {
  app_service_id = azurerm_app_service.app.id
  subnet_id      = azurerm_subnet.subnet_appsvc.id
}