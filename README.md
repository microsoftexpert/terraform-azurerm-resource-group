# ☁️ Azure **Resource Group** Terraform Module

> Create and govern a single Azure resource group — the ownership boundary every resource-scoped module deploys into — with optional management locks, on `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E4.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![resources](https://img.shields.io/badge/resources-2-2E7D32)](#)

## 🧩 Overview

- 📦 Creates one **`azurerm_resource_group`** — the region-bound container that scopes lifecycle, RBAC, policy, and billing for everything inside it.
- 🔒 Optionally applies a keyed map of **`azurerm_management_lock`** records (`CanNotDelete` or `ReadOnly`) to protect the group from accidental deletion or change.
- 🏷️ Applies a consistent **`tags`** map to the group.
- 🔗 Emits `id`, `name`, and `location` — the three values nearly every downstream module consumes.

> 💡 **Why it matters:** the resource group is the root of almost every Azure composition. A predictable, tagged, optionally locked group with clean outputs lets every sibling module wire in by reference instead of hard-coding names and regions — and keeps ownership boundaries reviewable.

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

## 🗺️ Where this fits in the family

```mermaid
flowchart TD
  CALLER["Caller / composition"]
  RG["terraform-azurerm-resource-group"]
  ARG["azurerm_resource_group"]
  LOCK["azurerm_management_lock (optional)"]
  VNET["terraform-azurerm-virtual-network"]
  KV["terraform-azurerm-key-vault"]
  SA["terraform-azurerm-storage-account"]
  RA["terraform-azurerm-role-assignments"]

  CALLER -->|"name, location, tags"| RG
  RG --> ARG
  RG -->|"optional locks"| LOCK
  RG -->|"name + location"| VNET
  RG -->|"name + location"| KV
  RG -->|"name + location"| SA
  RG -->|"id (scope)"| RA

  classDef this fill:#0078D4,color:#ffffff,stroke:#004578,stroke-width:2px;
  classDef key fill:#004578,color:#ffffff,stroke:#004578;
  class RG this;
  class ARG key;
```

## 🧬 What this module builds

```mermaid
flowchart LR
  I1["name (required)"]
  I2["location (required)"]
  I3["managed_by (optional)"]
  I4["management_locks (map, optional)"]
  I5["tags"]

  RG["azurerm_resource_group.this"]
  LOCK["azurerm_management_lock.this<br/>for_each = management_locks"]

  O1["id"]
  O2["name"]
  O3["location"]
  O4["management_lock_ids"]

  I1 --> RG
  I2 --> RG
  I3 --> RG
  I5 --> RG
  I4 --> LOCK
  RG -->|"scope = this.id"| LOCK
  RG --> O1
  RG --> O2
  RG --> O3
  LOCK --> O4

  classDef key fill:#004578,color:#ffffff,stroke:#004578;
  classDef this fill:#0078D4,color:#ffffff,stroke:#004578,stroke-width:2px;
  class RG key;
  class LOCK this;
```

**Resource inventory**

| Resource | Cardinality | Role |
|---|---|---|
| `azurerm_resource_group.this` | 1 (keystone) | The resource group itself. |
| `azurerm_management_lock.this` | 0..N (`for_each`) | Optional deletion/modification locks, keyed by lock name. |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| Provider | `hashicorp/azurerm` `~> 4.0` |
| Provider block | **None in this module** — the caller configures `provider "azurerm" { features {} }`, auth, and subscription. |

**Schema notes that bite**

- `name` is **immutable** — changing it destroys and recreates the group and everything scoped to it.
- `location` is **immutable** — a region change forces replacement.
- A `ReadOnly` lock blocks *updates*, not only deletes; it can cause unrelated updates elsewhere in the same apply to fail.
- Contributor **cannot** manage locks — lock write actions (`Microsoft.Authorization/locks/*`) require Owner or User Access Administrator.
- `managed_by` is normally set by Azure for service-created groups; setting it by hand on a caller-owned group is rarely correct.

## 🔑 Required Azure RBAC Roles / Permissions

- **Contributor** at the target subscription (or a custom role with `Microsoft.Resources/subscriptions/resourceGroups/write` and `.../delete`) to create and manage the group.
- To manage locks, **`Microsoft.Authorization/locks/*`** at the group scope — held by **Owner** or **User Access Administrator** (Contributor alone is not sufficient).

## Azure Prerequisites

- The `Microsoft.Resources` resource provider registered on the subscription (registered by default).
- A subscription the deploying identity can create resource groups in.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription; the module declares none of these.

## 📁 Module Structure

```text
terraform-azurerm-resource-group/
├── providers.tf     # required_version + azurerm ~> 4.0; no provider block
├── variables.tf     # name, location, managed_by, management_locks, tags, timeouts
├── main.tf          # azurerm_resource_group.this + for_each azurerm_management_lock.this
├── outputs.tf       # id, name, location, management_lock_ids
├── README.md        # this document
├── SCOPE.md         # cross-module contract
├── LICENSE          # MIT
└── .gitignore       # canonical Terraform ignore set
```

## ⚙️ Quick Start

```hcl
# The caller configures the provider, including the mandatory features {} block.
provider "azurerm" {
  features {}
}

module "resource_group" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-platform-shared-eastus2"
  location = "eastus2"

  tags = {
    environment = "shared"
    owner       = "platform-team"
  }
}
```

> ℹ️ Pin the module by immutable tag (`?ref=v1.0.0`), never a branch.

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | From |
|---|---|---|
| `name` | `string` | caller (the group name to create) |
| `location` | `string` | caller (a US Azure region) |
| `managed_by` | `string` (optional) | caller / a managing resource `id` |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource group Resource ID | role/policy assignment scope, locks, any group-scoped module |
| `name` | Resource group name | every resource-scoped module (as `resource_group_name`) |
| `location` | Resource group region | regional modules (as their `location`) |
| `management_lock_ids` | map: lock key → lock ID | audit / downstream reference |

## 📚 Example Library

<details><summary><strong>1 · Minimal (secure baseline)</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-app-prod-eastus2"
  location = "eastus2"
}
```

> 💡 The empty call creates a plain, unlocked group — no lock is applied so routine teardown is not blocked.
</details>

<details><summary><strong>2 · With a governance tag set</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-data-prod-eastus2"
  location = "eastus2"

  tags = {
    environment  = "prod"
    cost_center  = "CC-4820"
    data_class   = "confidential"
    owner        = "data-platform"
  }
}
```
</details>

<details><summary><strong>3 · Protect against deletion (CanNotDelete)</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-prod-shared-eastus2"
  location = "eastus2"

  management_locks = {
    "protect-prod" = {
      lock_level = "CanNotDelete"
      notes      = "Production shared services — deletion requires change control."
    }
  }
}
```

> 🔒 A `CanNotDelete` lock blocks deletion of the group and its contents until the lock is removed.
</details>

<details><summary><strong>4 · Freeze changes (ReadOnly)</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-audit-locked-eastus2"
  location = "eastus2"

  management_locks = {
    "freeze" = {
      lock_level = "ReadOnly"
      notes      = "Frozen for audit; no changes until sign-off."
    }
  }
}
```

> ⚠️ `ReadOnly` blocks updates as well as deletes — including updates from other modules in the same apply. Apply this last.
</details>

<details><summary><strong>5 · Multiple locks on one group</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-regulated-eastus2"
  location = "eastus2"

  management_locks = {
    "no-delete" = { lock_level = "CanNotDelete", notes = "Regulated workload." }
    "freeze"    = { lock_level = "ReadOnly" }
  }
}
```

> ℹ️ Locks are keyed by name; the map key is the lock's stable `for_each` key.
</details>

<details><summary><strong>6 · Service-managed group (managed_by)</strong></summary>

```hcl
module "rg" {
  source     = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name       = "rg-managed-app-eastus2"
  location   = "eastus2"
  managed_by = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-mgmt/providers/Microsoft.Solutions/applications/my-managed-app"
}
```

> ℹ️ Set `managed_by` only when another resource genuinely owns the group's lifecycle.
</details>

<details><summary><strong>7 · Custom timeouts</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-slow-tenant-eastus2"
  location = "eastus2"

  timeouts = {
    create = "30m"
    delete = "30m"
  }
}
```
</details>

<details><summary><strong>8 · Region variants (US regions)</strong></summary>

```hcl
module "rg_east" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-web-prod-eastus"
  location = "eastus"
}

module "rg_west" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-web-prod-westus2"
  location = "westus2"
}
```
</details>

<details><summary><strong>9 · <code>for_each</code> at scale (a group per environment)</strong></summary>

```hcl
locals {
  groups = {
    dev  = { location = "eastus2",  lock = false }
    test = { location = "eastus2",  lock = false }
    prod = { location = "centralus", lock = true }
  }
}

module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  for_each = local.groups

  name     = "rg-app-${each.key}-${each.value.location}"
  location = each.value.location

  management_locks = each.value.lock ? {
    "protect" = { lock_level = "CanNotDelete", notes = "Environment: ${each.key}" }
  } : {}

  tags = { environment = each.key }
}
```

> 💡 Instantiate the module with `for_each` to manage many parallel groups without re-indexing.
</details>

<details><summary><strong>10 · Naming convention from a locals block</strong></summary>

```hcl
locals {
  prefix   = "rg"
  workload = "payments"
  env      = "prod"
  region   = "eastus2"
}

module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "${local.prefix}-${local.workload}-${local.env}-${local.region}"
  location = local.region
  tags     = { workload = local.workload, environment = local.env }
}
```
</details>

<details><summary><strong>11 · Feed a virtual network</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-network-prod-eastus2"
  location = "eastus2"
}

module "vnet" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-network.git?ref=v1.0.0"
  name                = "vnet-prod-eastus2"
  resource_group_name = module.rg.name
  location            = module.rg.location
  address_space       = ["10.20.0.0/16"]
}
```
</details>

<details><summary><strong>12 · Use the <code>id</code> as an RBAC scope</strong></summary>

```hcl
module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-team-eastus2"
  location = "eastus2"
}

module "rg_roles" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"
  scope  = module.rg.id

  role_assignments = {
    "reader-team" = {
      role_definition_name = "Reader"
      principal_id         = var.team_group_object_id
    }
  }
}
```

> 🔒 Grant least privilege at the group scope rather than the subscription.
</details>

<details><summary><strong>13 · 🏗️ End-to-end composition</strong></summary>

Wire the resource group's outputs into a small landing zone: a Key Vault, a virtual network, and a group-scoped role assignment. Every sibling consumes `module.rg.name` / `.location` / `.id`.

```hcl
provider "azurerm" {
  features {}
}

module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-lz-prod-eastus2"
  location = "eastus2"

  management_locks = {
    "protect-prod" = { lock_level = "CanNotDelete", notes = "Landing zone core." }
  }

  tags = { environment = "prod", workload = "landing-zone" }
}

module "vnet" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-network.git?ref=v1.0.0"
  name                = "vnet-lz-prod-eastus2"
  resource_group_name = module.rg.name
  location            = module.rg.location
  address_space       = ["10.30.0.0/16"]
}

module "kv" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-key-vault.git?ref=v1.0.0"
  name                = "kv-lz-prod-eus2"
  resource_group_name = module.rg.name
  location            = module.rg.location
  tenant_id           = var.tenant_id
}

module "rg_roles" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"
  scope  = module.rg.id

  role_assignments = {
    "platform-contributor" = {
      role_definition_name = "Contributor"
      principal_id         = var.platform_group_object_id
    }
  }
}
```

> 💡 The lock on the group protects the whole landing zone; apply the `ReadOnly` variant only once the environment is stable.
</details>

## 📥 Inputs

| Name | Type | Required | Default | Description |
|---|---|:---:|---|---|
| `name` | `string` | ✅ | — | Resource group name (1–90 chars). Immutable. |
| `location` | `string` | ✅ | — | Azure region. Immutable. |
| `managed_by` | `string` | — | `null` | Resource ID of a managing resource, if any. |
| `management_locks` | `map(object)` | — | `{}` | Keyed map of locks (`CanNotDelete` / `ReadOnly`). |
| `tags` | `map(string)` | — | `{}` | Tags applied to the group. |
| `timeouts` | `object` | — | `null` | Optional create/read/update/delete timeouts. |

<details><summary><strong>Full variable schemas</strong></summary>

```hcl
variable "name"       { type = string }                 # 1–90 chars; immutable
variable "location"   { type = string }                 # e.g. eastus2; immutable
variable "managed_by" { type = string, default = null }

variable "management_locks" {
  type = map(object({
    lock_level = string             # "CanNotDelete" | "ReadOnly"
    notes      = optional(string)
  }))
  default = {}
}

variable "tags" { type = map(string), default = {} }

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
```
</details>

## 🧾 Outputs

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

## 🧠 Architecture Notes

- **Immutable identity.** `name` and `location` force replacement. Because the group is the scope for everything inside it, treat a rename as a rebuild of the whole environment.
- **Locks are a separate resource, keyed for stability.** `management_locks` is a `map(object(...))` rendered with `for_each`, never `count`, so renaming or removing one lock never re-indexes the others. The map key is the lock's `name` and its `scope` is `azurerm_resource_group.this.id`, so Terraform creates the group before the lock and removes the lock before the group.
- **`ReadOnly` is heavier than it looks.** It blocks updates across the group; sequencing matters when other modules mutate resources in the same group during the same apply.
- **No secrets.** This module accepts and emits none; there is nothing marked `sensitive`.
- **`features {}` dependence.** Like every module in this suite, it carries no `provider {}` block; the caller's root module must configure `provider "azurerm" { features {} }`.

## 🧱 Design Principles

| Concern | Secure default (empty call) | Opt-out (caller types it) |
|---|---|---|
| Deletion protection | No lock applied (routine teardown not blocked) | Add a `CanNotDelete` / `ReadOnly` entry to `management_locks` |
| `lock_level` values | Constrained to `CanNotDelete` / `ReadOnly` at parse time | — (invalid values fail at `plan`) |
| `managed_by` | `null` (caller-owned group) | Set a managing resource ID |
| Tags | `{}` | Supply a tag map |

## 🚀 Runbook

```powershell
cd terraform-azurerm-resource-group
terraform init -backend=false
terraform validate
terraform fmt -check
# clean the working dir before committing
Remove-Item -Recurse -Force .terraform -ErrorAction SilentlyContinue
```

> Pin the module by tag (`?ref=v1.0.0`), never a branch. This library is plan-only during authoring; a human runs `terraform plan` / `apply` from CI against a real subscription.

## 🧪 Testing

The offline proof gate — `terraform init -backend=false`, `terraform validate`, `terraform fmt -check` — verifies the configuration is type-correct against the pinned `azurerm ~> 4.0` schema and canonically formatted, with no cloud calls. It catches every typing mistake the `object()` schemas are designed to surface (for example an invalid `lock_level`). What it does **not** exercise: whether the deploying identity actually holds the RBAC to create the group or manage locks, and whether the region accepts the request — those surface only under `terraform plan` against real credentials, run by a human from CI.

## 💬 Example Output

```console
$ terraform output
id                  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-lz-prod-eastus2"
location            = "eastus2"
management_lock_ids = {
  "protect-prod" = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-lz-prod-eastus2/providers/Microsoft.Authorization/locks/protect-prod"
}
name                = "rg-lz-prod-eastus2"
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `AuthorizationFailed` creating the group | Identity lacks `Microsoft.Resources/subscriptions/resourceGroups/write` | Grant Contributor (or a custom role) at the subscription. |
| `AuthorizationFailed` creating a lock | Contributor cannot manage locks | Grant Owner or User Access Administrator at the group scope. |
| Group deletion hangs / fails | An active `CanNotDelete` / `ReadOnly` lock | Remove the lock (empty `management_locks`) and re-apply before destroy. |
| Unrelated updates fail in the same apply | A `ReadOnly` lock froze the group mid-apply | Sequence the lock last, or split it into a separate apply. |
| Plan wants to replace the group | `name` or `location` changed | Both are immutable; revert, or accept a full rebuild of the group's contents. |
| Perpetual diff on `managed_by` | Azure set it for a service-created group | Set `managed_by` to match, or manage that group outside this module. |

## 🔗 Related Docs

- Provider resource: [`azurerm_resource_group`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group)
- Provider resource: [`azurerm_management_lock`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/management_lock)
- Sibling modules: `terraform-azurerm-virtual-network`, `terraform-azurerm-key-vault`, `terraform-azurerm-role-assignments`, `terraform-azurerm-policy-assignment`
- This module's cross-module contract: [`SCOPE.md`](./SCOPE.md)

---
> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
