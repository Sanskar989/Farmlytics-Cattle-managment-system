import boto3
import time

dynamodb = boto3.client('dynamodb', region_name='ap-south-1')
cloudwatch = boto3.client('logs', region_name='ap-south-1')

# 1. Update the item with a String 'S' for temperature = 45.0, simulating a bad user manual edit.
# Currently making it 'Healthy' so that the lambda is forced to heal it to 'At Risk'.
print("Simulating manual AWS Console edit with String type...")
dynamodb.update_item(
    TableName='FarmlyticsCattleTelemetry',
    Key={
        'cattleId': {'S': 'CATTLE_B36CB071'},
        'timestamp': {'S': '2026-03-24 09:41:51'}
    },
    UpdateExpression="SET temperature = :t, #s = :s",
    ExpressionAttributeNames={'#s': 'status'},
    ExpressionAttributeValues={
        ':t': {'S': '45.0'},    # Bad string edit
        ':s': {'S': 'Healthy'}  # Bad status
    }
)

time.sleep(5) # Wait for stream
print("Fetching Lambda logs...")

response = cloudwatch.filter_log_events(
    logGroupName='/aws/lambda/farmlytics-eks-cluster-cattle-query',
    filterPattern="DEBUG Stream",
    limit=5
)
for event in response.get('events', []):
    print(event['message'])

response2 = cloudwatch.filter_log_events(
    logGroupName='/aws/lambda/farmlytics-eks-cluster-cattle-query',
    filterPattern="Self-Healing",
    limit=5
)
for event in response2.get('events', []):
    print(event['message'])
