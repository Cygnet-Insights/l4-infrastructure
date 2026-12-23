# The client's monthly budget, on the account prod runs in: the account's whole cost each month, its people told by
# email at 80 % and 100 % of what has been spent, and at 100 % of what AWS forecasts the month will reach. prod's
# cluster root alone takes one; budget_emails are who is told.
variable "budget" {
  description = "The month's budget for the account, in prod's cluster root alone: a whole amount and its currency; null for none."
  type = object({
    amount   = string
    currency = string
  })
  default = null
}

variable "budget_emails" {
  description = "Who the budget tells when spending reaches 80 % or 100 % of it, or AWS forecasts the month past it."
  type        = list(string)
  default     = []
}

locals {
  budget_alerts = [
    { threshold = 80, type = "ACTUAL" },
    { threshold = 100, type = "ACTUAL" },
    { threshold = 100, type = "FORECASTED" },
  ]
}

resource "aws_budgets_budget" "monthly" {
  count        = var.budget == null ? 0 : 1
  name         = "${var.cluster_name}-monthly"
  budget_type  = "COST"
  limit_amount = var.budget.amount
  limit_unit   = var.budget.currency
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = local.budget_alerts
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = var.budget_emails
    }
  }

  lifecycle {
    precondition {
      condition     = length(var.budget_emails) > 0
      error_message = "A budget tells someone: set budget_emails in prod's cluster root's terraform.tfvars."
    }
  }
}
