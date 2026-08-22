variable "name" {
  description = <<-EOT
    Name of the resource group.

    Force-new, and the highest-consequence force-new field in this library. The group is the ownership
    boundary for everything inside it, so renaming it does not rename anything -- it plans the destruction of
    the group and, with it, every resource any sibling module placed in it. Treat a rename as a rebuild of the
    environment, not an edit.

    The force-new fact is not visible in the provider's binary schema, which carries no force-new information
    at all, and it is not visible in the resource file either: the field is declared through a shared schema
    helper rather than inline, so grepping the resource for a force-new marker finds nothing. It is settled
    only by reading that helper.

    The validation below mirrors the provider's own name validator exactly -- 1 to 90 characters, no trailing
    period, and only ASCII letters, digits, dash, underscore, period and parentheses. It is deliberately not
    stricter than the provider: Azure's own documented rules are looser in places (Unicode letters), but the
    provider rejects those before any API call, so a name this module accepts is a name the provider accepts.
    A full Resource ID pasted here is rejected by the same rule, because it contains slashes.
  EOT
  type        = string

  validation {
    condition     = var.name != null && length(coalesce(var.name, "")) >= 1 && length(coalesce(var.name, "")) <= 90
    error_message = "name must be between 1 and 90 characters (Azure resource group name limit)."
  }

  validation {
    condition     = can(regex("^[-\\w._()]+$", coalesce(var.name, "")))
    error_message = "name may only contain ASCII alphanumeric characters, dash, underscore, period and parentheses. A value containing \"/\" is a Resource ID, not a name."
  }

  validation {
    condition     = !endswith(coalesce(var.name, "x"), ".")
    error_message = "name may not end with a period; Azure rejects it."
  }
}

variable "location" {
  description = <<-EOT
    Azure region for the resource group (for example "eastus", "eastus2", "westus2", "centralus").

    Force-new. A region change destroys and recreates the group and everything scoped to it, exactly as a
    rename does. Like `name`, this comes from a shared schema helper, so the force-new fact is invisible in
    both the binary schema and the resource file.

    The provider normalizes this value by lowercasing it and stripping spaces before comparing it to Azure's
    region list, and it suppresses the resulting diff. "East US 2", "eastus2" and "EastUS2" are therefore the
    same region to Terraform and none of them will show a perpetual diff. That is why this module does not
    validate the value against a lowercase region list or a fixed set of US regions: doing so would reject
    legal input the provider accepts. It validates only that the value is non-empty and is not a Resource ID
    passed by mistake -- the region list itself belongs to the provider, which checks it against the live
    catalogue of regions your subscription can reach.

    A resource group is metadata and exists in one region, but resources inside it do not have to. The
    group's region determines where its metadata lives, not where its contents run.
  EOT
  type        = string

  validation {
    condition     = var.location != null && trimspace(coalesce(var.location, "")) != ""
    error_message = "location must be a non-empty Azure region name, for example \"eastus2\"."
  }

  validation {
    condition     = !startswith(coalesce(var.location, "x"), "/")
    error_message = "location must be a region name such as \"eastus2\", not a Resource ID. A value beginning with \"/\" is an id -- check whether a module output was wired to the wrong argument."
  }
}

variable "managed_by" {
  description = <<-EOT
    Optional ID of the resource or application that owns this resource group's lifecycle -- the value Azure
    itself sets on groups it creates on a service's behalf, such as the locked infrastructure group behind a
    managed application.

    Two facts about this field are easy to get wrong. First, it is NOT force-new: the provider has an update
    path that patches it, so changing or clearing it modifies the group in place rather than replacing it.
    Second, the provider does not validate it as a Resource ID -- its only check is that the string is not
    empty. That check is mirrored below; the shape of the value is not, because the provider publishes no
    shape and inventing one here could reject something Azure accepts.

    Leave this null unless another resource genuinely owns the group. Setting it by hand on a caller-owned
    group is rarely correct, and setting it to a value Azure disagrees with is the usual cause of a diff that
    reappears on every plan.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.managed_by == null ? true : trimspace(var.managed_by) != ""
    error_message = "managed_by must be a non-empty string when set; the provider rejects an empty value. Omit the argument (or set it to null) to leave the group caller-owned."
  }
}

variable "management_locks" {
  description = <<-EOT
    Optional map of management locks to place on this resource group. The map key is the lock NAME and is also
    the `for_each` key, so it must be stable: renaming a key destroys one lock and creates another.

      management_locks = {
        "<lock-name>" = {
          lock_level = "CanNotDelete" | "ReadOnly"
          notes      = optional string describing why the lock exists (max 512 characters)
        }
      }

    A lock applies to the group AND to everything inside it, including resources other modules create. The two
    levels are not a mild and a strong version of the same thing:

      CanNotDelete -- authorized users can read and modify resources in the group, but not delete them.
      ReadOnly     -- authorized users can only read. This blocks UPDATES as well as deletes, including
                      updates from sibling modules in the same apply, which surface as unrelated-looking
                      failures elsewhere in the run. ReadOnly also blocks deletion; it is a superset.

    Both are opt-in and no lock is applied by default, so routine teardown is not blocked by an empty call.

    Locks require Microsoft.Authorization/locks/* at the group scope, which Owner and User Access
    Administrator hold and Contributor does not. An identity that can create the group may still be unable to
    lock it, and that failure arrives mid-apply after the group already exists.

    On destroy, Terraform removes the lock before the group, because the lock's scope references the group's
    id. A lock created OUTSIDE this module has no such dependency and will block the group's deletion.

    Every lock argument is force-new, including `notes`: editing the note text destroys and recreates the
    lock, leaving a brief window in which the group is unprotected.

    Validation mirrors the provider: notes are capped at 512 characters and the lock name at 259. The
    provider's name character check is effectively vacuous -- its pattern is unanchored, so any name
    containing a single legal character passes -- so it is documented rather than enforced here. Azure's own
    rule is alphanumerics, dashes, underscores.
  EOT
  type = map(object({
    lock_level = string
    notes      = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for lock in var.management_locks : contains(["CanNotDelete", "ReadOnly"], lock.lock_level)])
    error_message = "Each management lock's lock_level must be exactly one of: CanNotDelete, ReadOnly (case-sensitive). ReadOnly blocks updates as well as deletes."
  }

  validation {
    condition     = alltrue([for lock in var.management_locks : lock.notes == null ? true : length(lock.notes) <= 512])
    error_message = "A management lock's notes may be at most 512 characters; Azure rejects anything longer."
  }

  validation {
    condition     = alltrue([for k, lock in var.management_locks : length(k) > 0 && length(k) < 260])
    error_message = "Each management_locks key is used as the lock's name and must be between 1 and 259 characters."
  }
}

variable "tags" {
  description = <<-EOT
    Tags to apply to the resource group. Tags are not inherited by the resources inside it -- Azure does not
    cascade them -- so a composition that wants a consistent tag set must pass this module's `tags` output
    into its sibling modules explicitly.

    Validation mirrors the provider's own limits: at most 50 tags, keys at most 512 characters, values at most
    256 characters. Tags are not force-new; they patch in place.

    Do not put secrets, credentials or personal data in tags. Tag values are readable by anyone with Reader on
    the group, they appear in cost and inventory exports, and they are not redacted anywhere.
  EOT
  type        = map(string)
  default     = {}

  validation {
    condition     = length(var.tags) <= 50
    error_message = "A maximum of 50 tags can be applied to an Azure resource."
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) <= 512])
    error_message = "The maximum length for a tag key is 512 characters."
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(v) <= 256])
    error_message = "The maximum length for a tag value is 256 characters."
  }
}

variable "timeouts" {
  description = <<-EOT
    Optional create/read/update/delete timeouts for the resource group, as Go duration strings (for example
    "30m"). Provider defaults are generous because this resource waits on eventual consistency at both ends:
    90m create, 5m read, 90m update, 90m delete.

    Any key not listed in the object type below is silently DISCARDED by Terraform's object-type conversion
    rather than rejected, so a misspelled key produces no error and no effect. This is the one input mistake
    in this module that gives no signal at all.

    Note what the delete timeout does and does not cover. When the caller's provider leaves
    `prevent_deletion_if_contains_resources` at its default, the provider first runs a separate check for
    resources still inside the group, and that check has its own fixed ten-minute budget which this value does
    not change. Only the ARM delete that follows is governed by the delete timeout here.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
