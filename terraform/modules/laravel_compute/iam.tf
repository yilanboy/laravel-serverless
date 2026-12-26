data "aws_partition" "current" {}
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

resource "aws_iam_role" "lambda_execution" {
  name = "${var.app_name}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "lambda.amazonaws.com"
          ]
        }
        Action = [
          "sts:AssumeRole"
        ]
      }
    ]
  })
}

locals {
  lambda_function_log_group_arn_wildcard = join(":", [
    "arn",
    data.aws_partition.current.partition,
    "logs",
    data.aws_region.current.region,
    data.aws_caller_identity.current.account_id,
    "log-group",
    "/aws/lambda/${var.app_name}*",
    "*"
  ])
}

data "aws_iam_policy_document" "lambda_execution" {
  statement {
    sid = "AllowLambdaLogging"

    actions = [
      "logs:CreateLogStream",
      "logs:CreateLogGroup",
      "logs:TagResource"
    ]

    resources = [
      local.lambda_function_log_group_arn_wildcard
    ]

    effect = "Allow"
  }

  statement {
    sid = "AllowLambdaPutLogEvents"

    actions = [
      "logs:PutLogEvents"
    ]

    resources = [
      "${local.lambda_function_log_group_arn_wildcard}:*"
    ]

    effect = "Allow"
  }

  dynamic "statement" {
    for_each = var.aws_bucket_arn != "" ? [1] : []

    content {
      sid = "AllowS3Access"

      actions = [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject"
      ]

      resources = [
        "${var.aws_bucket_arn}/*"
      ]

      effect = "Allow"
    }
  }

  statement {
    sid = "AllowDynamoDBAccess"

    actions = [
      "dynamodb:DescribeTable",
      "dynamodb:Query",
      "dynamodb:Scan",
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:UpdateItem",
      "dynamodb:DeleteItem"
    ]

    resources = [
      var.dynamodb_table_arn
    ]

    effect = "Allow"
  }

  statement {
    sid = "AllowSQSAccess"

    actions = [
      "sqs:SendMessage",
      "sqs:ChangeMessageVisibility",
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:GetQueueAttributes"
    ]

    resources = [
      var.sqs_queue_arn
    ]

    effect = "Allow"
  }

  statement {
    sid = "AllowDSQLAccess"

    actions = [
      "dsql:DbConnectAdmin",
      "dsql:DbConnect"
    ]

    resources = [
      "arn:${data.aws_partition.current.partition}:dsql:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:cluster/*"
    ]

    effect = "Allow"
  }
}

resource "aws_iam_policy" "lambda_execution" {
  name   = "${var.app_name}-lambda-policy"
  policy = data.aws_iam_policy_document.lambda_execution.json
}

resource "aws_iam_role_policy_attachment" "lambda_execution" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_execution.arn
}
