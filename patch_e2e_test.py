import boto3
import time

dynamodb = boto3.client('dynamodb', region_name='ap-south-1')

# 1. Get an existing item
res = dynamodb.scan(TableName='FarmlyticsCattleTelemetry', Limit=1)
item = res['Items'][0]
cid = item['cattleId']['S']
ts = item['timestamp']['S']

print(f"Targeting existing record: {cid} at {ts}")

# 2. Force it to have a healthy temperature but an AT RISK status
print("Updating DB: setting temperature=38.0 (Healthy) but status='At Risk' (Incorrect)")
dynamodb.update_item(
    TableName='FarmlyticsCattleTelemetry',
    Key={'cattleId': {'S': cid}, 'timestamp': {'S': ts}},
    UpdateExpression="SET temperature = :t, #s = :s",
    ExpressionAttributeNames={'#s': 'status'},
    ExpressionAttributeValues={
        ':t': {'N': '38.0'},
        ':s': {'S': 'At Risk'}
    }
)

# 3. Wait for Stream
print("Waiting 15 seconds for DynamoDB Stream -> Lambda -> DynamoDB Update...")
for i in range(15):
    time.sleep(1)

# 4. Check if it healed
res = dynamodb.get_item(
    TableName='FarmlyticsCattleTelemetry',
    Key={'cattleId': {'S': cid}, 'timestamp': {'S': ts}}
)
healed_item = res.get('Item', {})
healed_status = healed_item.get('status', {}).get('S')
healed_temp = healed_item.get('temperature', {}).get('N')

print(f"Final DB state => Temperature: {healed_temp}, Status: {healed_status}")
if healed_status == 'Healthy':
    print("SUCCESS: Self-healing works perfectly end-to-end!")
else:
    print("FAILURE: Stream processor did not run or failed to heal the item.")
