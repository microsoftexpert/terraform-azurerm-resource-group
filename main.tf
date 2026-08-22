resource "azurerm_resource_group" "this" {
  name       = var.name
  location   = var.location
  managed_by = var.managed_by
  tags       = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}

resource "azurerm_management_lock" "this" {
  for_each = var.management_locks

  name       = each.key
  scope      = azurerm_resource_group.this.id
  lock_level = each.value.lock_level
  notes      = try(each.value.notes, null)
}
