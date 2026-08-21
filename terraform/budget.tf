# 1. Create the Budget
resource "aws_budgets_budget" "chatbot_budget" {
  name              = "${var.project_name}-monthly-budget"
  budget_type       = "COST"
  limit_amount      = "10.00" # Change this to your limit
  limit_unit        = "USD"
  time_unit         = "MONTHLY"

  notification {
    comparison_operator = "GREATER_THAN"
    threshold           = 100 # 100% of the budget
    threshold_type      = "PERCENTAGE"
    notification_type   = "ACTUAL"
    subscriber_email_addresses = ["nityananda.nayak@gmail.com"]
  }
}

# 2. Create an Execution Role so AWS Budgets has permission to apply the policy
resource "aws_iam_role" "budgets_execution_role" {
  name = "${var.project_name}-budgets-exec"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "budgets.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# 3. Give the Execution Role permission to attach policies to your Lambda role
resource "aws_iam_role_policy" "budgets_execution_policy" {
  name = "${var.project_name}-budgets-exec-policy"
  role = aws_iam_role.budgets_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:ListRolePolicies",
          "iam:GetRole"
        ]
        # Ensure "aws_iam_role.lambda_role" matches the exact resource name in your iam.tf
        Resource = aws_iam_role.lambda_role.arn 
      }
    ]
  })
}

# 4. Create the Kill Switch IAM Policy
data "aws_iam_policy_document" "kill_switch_policy" {
  statement {
    effect    = "Deny"
    actions   = ["lambda:InvokeFunction"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "kill_switch_policy" {
  name   = "${var.project_name}-kill-switch"
  policy = data.aws_iam_policy_document.kill_switch_policy.json
}

# 5. Attach the Kill Switch to your Budget Action
resource "aws_budgets_budget_action" "kill_switch" {
  budget_name        = aws_budgets_budget.chatbot_budget.name
  notification_type  = "ACTUAL"
  action_type        = "APPLY_IAM_POLICY"
  approval_model     = "AUTOMATIC"
  execution_role_arn = aws_iam_role.budgets_execution_role.arn

  action_threshold {
    action_threshold_value = 100
    action_threshold_type  = "PERCENTAGE"
  }

  definition {
    iam_action_definition {
      policy_arn = aws_iam_policy.kill_switch_policy.arn
      # Ensure "aws_iam_role.lambda_role" matches the exact resource name in your iam.tf
      roles       = [aws_iam_role.lambda_role.name] 
    }
  }

  # The Action resource also requires its own subscriber block
  subscriber {
    address           = "nityananda.nayak@gmail.com" # <--- CHANGE THIS
    subscription_type = "EMAIL"
  }
}