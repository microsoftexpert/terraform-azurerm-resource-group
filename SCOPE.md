# SCOPE — terraform-azurerm-resource-group

## Design intent
Manage a single Azure resource group as the ownership boundary that downstream modules deploy into, with an
optional set of management locks to protect it. The keystone `azurerm_resource_group` is named `this`;
management locks are rendered with `for_each` over a keyed map so adding or removing one lock never re-indexes
the rest. Secure by default: the empty call creates a plain, unlocked group (no lock is a deliberate default so
routine teardown is not blocked); a caller opts into `CanNotDelete` or `ReadOnly` protection explicitly. This
is a foundational primitive — a composition wires this group's `name`, `location`, and `id` into nearly every
resource-scoped module.

## In scope
- `azurerm_resource_group` — keystone `this` (single).
- `azurerm_management_lock` — `for_each` over a keyed map, only when the caller supplies `management_locks`.

## Out of scope / consumed by id
- The subscription and tenant (provider/caller concerns; never module inputs).
- Role assignments at this group's scope — compose `terraform-azurerm-role-assignments` against this group's `id`.
- Policy assignments at this group's scope — compose `terraform-azurerm-policy-assignment` against this group's `id`.
- Every resource that lives inside the group — each sibling module consumes `name` (as `resource_group_name`)
  and `location`, and creates its own resources.

## Consumes
| Input | Type | From |
|---|---|---|
| `name` | `string` | caller (the group name to create) |
| `location` | `string` | caller (a US Azure region) |
| `managed_by` | `string` (optional) | caller / a managing resource `id` |

## 🔑 Required Azure RBAC Roles / Permissions
- **Contributor** at the target subscription (or a custom role with
  `Microsoft.Resources/subscriptions/resourceGroups/write` and `.../delete`) to create and manage the group.
- To manage locks, **`Microsoft.Authorization/locks/*`** at the group scope — held by **Owner** or **User
  Access Administrator** (Contributor cannot manage locks).

## Azure Prerequisites
- The `Microsoft.Resources` resource provider registered on the target subscription (registered by default).
- A subscription the deploying identity can create resource groups in.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription; the module
  declares none of these.

## Emits
| Output | Description | Kind |
|---|---|---|
| `id` | The Azure Resource ID of the resource group, in the form /subscriptions/<subscription>/resourceGroups/<name> | Passthrough |
| `name` | The name of the resource group | Passthrough |
| `location` | The Azure region of the resource group, normalized by the provider: lowercased with spaces removed, so "East US 2" is emitted as "eastus2" regardless of how it was written in the input | Passthrough |
| `managed_by` | The ID of the resource or application that manages this group, or an empty string when the group is caller-owned | Passthrough |
| `tags` | The tag map actually applied to the group | Passthrough |
| `management_lock_ids` | Map of management lock key => the lock's Azure Resource ID | Derived |
| `management_lock_levels` | Map of management lock key => the lock level actually applied (CanNotDelete or ReadOnly) | Derived |
| `has_read_only_lock` | True when at least one ReadOnly lock is applied to this group | Derived |
| `deletion_is_locked` | True when any lock on this group blocks its deletion | Passthrough |
| `deletion_requires_empty_group_by_default` |  | Constant |
| `deletes_contained_resources_when_guard_disabled` |  | Constant |

> No plaintext secret is emitted.

## Provider gotchas
- The resource group `name` and `location` are immutable — changing either forces replacement of the group,
  which cascades to everything scoped to it.
- A `ReadOnly` lock blocks not just deletion but most updates to resources in the group, including by other
  modules in the same apply — apply locks last, or expect update failures elsewhere.
- Deleting a group with an active `CanNotDelete`/`ReadOnly` lock fails until the lock is removed; Terraform
  removes the lock before the group because the lock's `scope` implicitly depends on the group.
- `managed_by` is set by Azure for service-created groups (for example AKS node groups); setting it by hand on
  a caller-owned group is rarely correct.

## Design decisions
- Per this module suite's single-primary-resource convention, the group is the keystone named `this`; the
  optional management locks are the only owned children and use `for_each` over a keyed map (never `count`) so
  a lock rename never re-creates an unrelated lock.
- Per this suite's secure-by-default convention, no lock is applied by default (an explicit opt-in), and
  `lock_level` is constrained to the legal set (`CanNotDelete`, `ReadOnly`) at parse time.
- These are this module suite's conventions; all argument facts are confirmed against the live provider schema.
