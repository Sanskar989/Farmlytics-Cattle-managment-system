import os

path = r"d:\Farmlytics-infra-gitlab - Copy\farmlytics-eks-infra\lambda\cattle_query\index.py"
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

target = "def lambda_handler(event, context):"

replacement = '''def process_dynamodb_stream(event):
    for record in event.get('Records', []):
        if record.get('eventName') in ('INSERT', 'MODIFY'):
            new_image = record.get('dynamodb', {}).get('NewImage', {})
            if not new_image: continue
            
            cattle_id = new_image.get('cattleId', {}).get('S')
            timestamp = new_image.get('timestamp', {}).get('S')
            
            # Safely parse numeric conditions
            try:
                temp_val = new_image.get('temperature', {}).get('N')
                hr_val = new_image.get('heartbeat', {}).get('N')
                if not temp_val or not hr_val: continue
                temperature = float(temp_val)
                heartbeat = float(hr_val)
            except ValueError:
                continue
                
            current_status = new_image.get('status', {}).get('S')
            
            # Recompute expected status
            expected_status = "Healthy"
            if temperature >= 39.5 or temperature < 36.5 or heartbeat > 100 or heartbeat < 40:
                expected_status = "At Risk"
            
            if expected_status != current_status:
                print(f"Self-Healing mismatched status for {cattle_id} at {timestamp}: DB had {current_status}, automatically mathematically computed {expected_status}")
                table.update_item(
                    Key={'cattleId': cattle_id, 'timestamp': timestamp},
                    UpdateExpression="SET #s = :s",
                    ExpressionAttributeNames={'#s': 'status'},
                    ExpressionAttributeValues={':s': expected_status}
                )
    return {"message": "Stream processed"}

def lambda_handler(event, context):
    try:
        if "Records" in event and len(event["Records"]) > 0 and event["Records"][0].get("eventSource") == "aws:dynamodb":
            return process_dynamodb_stream(event)
            
'''

if target in content:
    content = content.replace(target, replacement)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)
    print("LAMBDA PATCH SUCCESS")
else:
    print("TARGET NOT FOUND IN LAMBDA")
