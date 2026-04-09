import os

filepath = r"d:\Farmlytics-infra-gitlab - Copy\farmlytics-eks-infra\modules\api-gateway\main.tf"
with open(filepath, "r", encoding="utf-8") as f:
    content = f.read()

target = 'resource "aws_apigatewayv2_route" "post_cattle_alert" {'
replacement = '''resource "aws_apigatewayv2_route" "put_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "PUT /cattle"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

resource "aws_apigatewayv2_route" "post_cattle_alert" {'''

if target in content:
    content = content.replace(target, replacement)
    with open(filepath, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)
    print("SUCCESS")
else:
    print("TARGET NOT FOUND")
