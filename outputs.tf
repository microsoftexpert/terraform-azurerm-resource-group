output "id" {
  description = "The Azure Resource ID of the resource group, in the form /subscriptions/<subscription>/resourceGroups/<name>. This is the value to use as the scope for role assignments, policy assignments and locks. Note that a resource-group ID is a prefix of the ID of everything inside it, so a scope check written against it must be anchored if it is meant to match the group alone."
  value       = azurerm_resource_group.this.id
}

output "name" {
  description = "The name of the resource group. Consumed by nearly every resource-scoped module in this suite as its `resource_group_name`."
  value       = azurerm_resource_group.this.name
}

output "location" {
  description = "The Azure region of the resource group, normalized by the provider: lowercased with spaces removed, so \"East US 2\" is emitted as \"eastus2\" regardless of how it was written in the input. Consumed by regional modules as their `location`. Because it is normalized here, wiring this output into siblings keeps a whole composition on one spelling of the region."
  value       = azurerm_resource_group.this.location
}

output "managed_by" {
  description = "The ID of the resource or application that manages this group, or an empty string when the group is caller-owned. A value appearing here that the configuration did not set means Azure claimed the group for a service, and the group should generally be managed through that service rather than through this module."
  value       = azurerm_resource_group.this.managed_by
}

output "tags" {
  description = "The tag map actually applied to the group. Azure does not cascade tags to the resources inside a group, so pass this into sibling modules explicitly if a composition is meant to carry a consistent tag set."
  value       = azurerm_resource_group.this.tags
}

output "management_lock_ids" {
  description = "Map of management lock key => the lock's Azure Resource ID. Empty when no locks are configured."
  value       = { for k, lock in azurerm_management_lock.this : k => lock.id }
}

output "management_lock_levels" {
  description = "Map of management lock key => the lock level actually applied (CanNotDelete or ReadOnly). Worth emitting separately from the IDs because the level, not the presence of a lock, is what determines whether other modules can still write to this group."
  value       = { for k, lock in azurerm_management_lock.this : k => lock.lock_level }
}

output "has_read_only_lock" {
  description = "True when at least one ReadOnly lock is applied to this group. A ReadOnly lock blocks updates to every resource in the group, not only deletions, so a sibling module in the same apply can fail with an authorization error that names a resource this module never touched. When this is true and a composition still mutates resources in the group, sequence the lock into its own later apply."
  value       = contains([for lock in var.management_locks : lock.lock_level], "ReadOnly")
}

output "deletion_is_locked" {
  description = "True when any lock on this group blocks its deletion. Both lock levels do: CanNotDelete by definition, and ReadOnly because read-only is a superset that forbids deletion as well as modification. Reading this is safer than counting CanNotDelete locks, which is the usual way this gets miscounted."
  value       = length(var.management_locks) > 0
}

output "deletion_requires_empty_group_by_default" {
  description = <<-EOT
    Always true, and stated as an output because the fact lives in the CALLER's provider block, where nothing
    in this module's plan or state can show it.

    At the pinned provider line the `features` flag `resource_group.prevent_deletion_if_contains_resources`
    defaults to true, and it defaults to true whether or not the caller writes a `resource_group` block inside
    `features {}` at all. With it on, destroying this group fails -- listing the offending resource IDs -- if
    anything still exists inside the group that Terraform is not itself removing in the same run. Resources
    created by a portal click, an ARM template, or another state file are exactly what it catches.

    The guard protects THIS resource and only this resource. It is read by the resource group's delete and
    nowhere else, so it says nothing about any other module in a composition.
  EOT
  value       = true
}

output "deletes_contained_resources_when_guard_disabled" {
  description = <<-EOT
    Always true, and the counterpart to the guard above. If the caller sets
    `prevent_deletion_if_contains_resources = false`, the provider skips the contents check entirely and
    issues the ARM delete directly -- and an ARM resource-group delete removes everything in the group,
    including resources Terraform has never heard of and cannot roll back.

    This is the largest blast radius any module in this suite carries, it is opted into in the caller's
    provider block rather than anywhere near this module, and there is no confirmation prompt and no plan
    output that enumerates what will be lost. Turn the flag off only for a specific, deliberate teardown, and
    turn it back on afterwards.
  EOT
  value       = true
}
