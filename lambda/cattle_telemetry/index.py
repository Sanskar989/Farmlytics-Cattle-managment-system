import json
import os
import boto3
from decimal import Decimal

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table(os.environ.get('DYNAMODB_TABLE', 'FarmlyticsCattleTelemetry'))

def lambda_handler(event, context):

    for record in event['Records']:
        body = json.loads(record['body'])

        item = {
            "cattleId": body["cattleId"],
            "timestamp": body["timestamp"],
            "location": body["location"],
            "age": Decimal(str(body["age"])),
            "temperature": Decimal(str(body["temperature"])),
            "heartbeat": Decimal(str(body["heartbeat"])),
            "status": "Healthy" if body["temperature"] < 39.5 else "At Risk"
        }

        table.put_item(Item=item)

    return {"status": "Inserted"}
