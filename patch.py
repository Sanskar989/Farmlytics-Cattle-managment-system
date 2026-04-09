import json
import os

# 1. Update variables.tf
var_path = r"d:\Farmlytics-infra-gitlab - Copy\farmlytics-eks-infra\modules\lambda-query\variables.tf"
with open(var_path, 'a', encoding='utf-8') as f:
    f.write('''
variable "dynamodb_stream_arn" {
  description = "ARN of the DynamoDB Stream"
  type        = string
}
''')

# 2. Update main.tf of lambda-query
main_path = r"d:\Farmlytics-infra-gitlab - Copy\farmlytics-eks-infra\modules\lambda-query\main.tf"
with open(main_path, 'r', encoding='utf-8') as f:
    main_content = f.read()

# Add stream permissions to the policy
policy_target = '''        Effect   = "Allow"
        Action   = "dynamodb:*"
        Resource = [
          var.dynamodb_table_arn,
          "${var.dynamodb_table_arn}/index/*"
        ]
      },'''
policy_replacement = '''        Effect   = "Allow"
        Action   = "dynamodb:*"
        Resource = [
          var.dynamodb_table_arn,
          "${var.dynamodb_table_arn}/index/*",
          var.dynamodb_stream_arn
        ]
      },
      {
        Effect   = "Allow"
        Action   = [
          "dynamodb:DescribeStream",
          "dynamodb:GetRecords",
          "dynamodb:GetShardIterator",
          "dynamodb:ListStreams"
        ]
        Resource = var.dynamodb_stream_arn
      },'''

if policy_target in main_content:
    main_content = main_content.replace(policy_target, policy_replacement)
else:
    print("Warning: could not find policy block to replace")

# Add the event source mapping
if 'aws_lambda_event_source_mapping' not in main_content:
    main_content += '''

# DynamoDB Stream Event Source Mapping
resource "aws_lambda_event_source_mapping" "dynamodb_trigger" {
  event_source_arn  = var.dynamodb_stream_arn
  function_name     = aws_lambda_function.cattle_query.arn
  starting_position = "LATEST"
}
'''
with open(main_path, 'w', encoding='utf-8') as f:
    f.write(main_content)

# 3. Update root main.tf to pass the variable
root_path = r"d:\Farmlytics-infra-gitlab - Copy\farmlytics-eks-infra\main.tf"
with open(root_path, 'r', encoding='utf-8') as f:
    root_content = f.read()

root_target = '''  dynamodb_table_arn  = module.dynamodb[0].table_arn
  sns_topic_arn       = module.sns.topic_arn'''
root_replacement = '''  dynamodb_table_arn  = module.dynamodb[0].table_arn
  dynamodb_stream_arn = module.dynamodb[0].stream_arn
  sns_topic_arn       = module.sns.topic_arn'''

if root_target in root_content:
    root_content = root_content.replace(root_target, root_replacement)
else:
    print("Warning: could not find root module block to replace")

with open(root_path, 'w', encoding='utf-8') as f:
    f.write(root_content)

print("Patching complete!")
