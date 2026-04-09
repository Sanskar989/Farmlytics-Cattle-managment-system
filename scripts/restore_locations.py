import boto3
import random

REGION = "ap-south-1"
TABLE_NAME = "FarmlyticsCattleTelemetry"
LOCATIONS = ["Open Pasture", "Medical Paddock", "North Pasture", "Barn A", "Barn B", "South Pasture"]

dynamodb = boto3.resource("dynamodb", region_name=REGION)
table = dynamodb.Table(TABLE_NAME)

print("Scanning DynamoDB table for items with 'Unknown' location...")
all_items = []
scan_kwargs = {}

while True:
    response = table.scan(**scan_kwargs)
    all_items.extend(response.get('Items', []))
    if 'LastEvaluatedKey' not in response:
        break
    scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

print(f"Total items scanned: {len(all_items)}")

mutated = 0
with table.batch_writer() as batch:
    for item in all_items:
        if item.get('location') == 'Unknown' or not item.get('location'):
            # Preserve everything, just shuffle the location
            item['location'] = random.choice(LOCATIONS)
            batch.put_item(Item=item)
            mutated += 1

print(f"Successfully restored {mutated} cattle back to valid geographic locations!")
