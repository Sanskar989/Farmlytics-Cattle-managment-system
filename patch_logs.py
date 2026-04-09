import boto3
import json

cloudwatch = boto3.client('logs', region_name='ap-south-1')
response = cloudwatch.filter_log_events(
    logGroupName='/aws/lambda/farmlytics-eks-cluster-cattle-query',
    limit=50
)
for event in response.get('events', []):
    print(event['message'])
