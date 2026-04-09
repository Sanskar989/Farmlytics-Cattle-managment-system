import os

# mock table name
os.environ['TABLE_NAME'] = 'FarmlyticsCattleTelemetry'
# mock sns
os.environ['SNS_TOPIC_ARN'] = 'arn'

import index

event = {
    "Records": [
        {
            "eventSource": "aws:dynamodb",
            "eventName": "MODIFY",
            "dynamodb": {
                "NewImage": {
                    "cattleId": {"S": "TEST"},
                    "timestamp": {"S": "2026-03"},
                    "temperature": {"S": "45.0"},  # Bad String
                    "heartbeat": {"N": "60"},
                    "status": {"S": "Healthy"}     # Mismatched status
                }
            }
        }
    ]
}

# mock boto3 table
class MockTable:
    def update_item(self, **kwargs):
        print(f"MOCK BOTO3 update_item called with kwargs: {kwargs}")

index.table = MockTable()

print("Result:", index.lambda_handler(event, {}))
