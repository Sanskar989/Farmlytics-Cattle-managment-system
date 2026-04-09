import json
import boto3
import os
from decimal import Decimal
from datetime import datetime

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table(os.environ['TABLE_NAME'])
sns_client = boto3.client('sns')
sns_topic_arn = os.environ.get('SNS_TOPIC_ARN')

CORS_HEADERS = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type",
    "Access-Control-Allow-Methods": "GET,POST,PUT,DELETE,OPTIONS",
    "Content-Type": "application/json"
}


def convert_decimal(obj):
    """Recursively convert Decimal to float for JSON serialization."""
    if isinstance(obj, list):
        return [convert_decimal(i) for i in obj]
    elif isinstance(obj, dict):
        return {k: convert_decimal(v) for k, v in obj.items()}
    elif isinstance(obj, Decimal):
        return float(obj)
    else:
        return obj


def respond(status_code, body):
    return {
        "statusCode": status_code,
        "headers": CORS_HEADERS,
        "body": json.dumps(body, separators=(',', ':'))
    }


# ============================================================
# GET /cattle?cattleId=X — single record lookup
# ============================================================

def handle_get_cattle(params):
    cattle_id = params.get("cattleId")
    if not cattle_id:
        return respond(400, {"message": "cattleId is required"})

    response = table.query(
        KeyConditionExpression="cattleId = :cid",
        ExpressionAttributeValues={":cid": cattle_id},
        ScanIndexForward=False,
        Limit=1
    )
    items = response.get("Items")
    if not items:
        return respond(404, {"message": "No data found"})

    return respond(200, convert_decimal(items[0]))


# ============================================================
# GET /cattle/list?limit=500 — paginated GSI query
# ============================================================

import concurrent.futures

# ============================================================
# GET /cattle/list — Full Parallel Scan
# ============================================================

def handle_list_cattle(params):
    # Retrieve segment info from frontend for distributed scan
    segment = int(params.get("segment", "0")) if params else 0
    total_segments = int(params.get("totalSegments", "1")) if params else 1
    
    all_items = []
    kwargs = {"Segment": segment, "TotalSegments": total_segments}
    
    while True:
        resp = table.scan(**kwargs)
        all_items.extend(resp.get("Items", []))
        if "LastEvaluatedKey" not in resp:
            break
        kwargs["ExclusiveStartKey"] = resp["LastEvaluatedKey"]

    # We do not sort here because the frontend will stitch and sort the segments globally
    result = {
        "items": convert_decimal(all_items),
        "count": len(all_items),
        "segment": segment,
        "totalSegments": total_segments
    }

    return respond(200, result)


# ============================================================
# GET /cattle/stats — Parallel aggregated statistics
# ============================================================

def scan_segment_stats(segment, total_segments):
    total = 0
    healthy = 0
    at_risk = 0
    temp_sum = 0.0
    hr_sum = 0.0
    locations = {}
    
    kwargs = {"Segment": segment, "TotalSegments": total_segments}
    while True:
        response = table.scan(**kwargs)
        for item in response.get("Items", []):
            total += 1
            status = item.get("status", "")
            if status == "Healthy":
                healthy += 1
            else:
                at_risk += 1
            temp_sum += float(item.get("temperature", 0))
            hr_sum += float(item.get("heartbeat", 0))
            loc = item.get("location", "Unknown")
            locations[loc] = locations.get(loc, 0) + 1
            
        if "LastEvaluatedKey" not in response:
            break
        kwargs["ExclusiveStartKey"] = response["LastEvaluatedKey"]
        
    return total, healthy, at_risk, temp_sum, hr_sum, locations

def handle_stats(params):
    total = 0
    healthy = 0
    at_risk = 0
    temp_sum = 0.0
    hr_sum = 0.0
    locations = {}

    total_segments = 5
    with concurrent.futures.ThreadPoolExecutor(max_workers=total_segments) as executor:
        futures = [executor.submit(scan_segment_stats, i, total_segments) for i in range(total_segments)]
        for fut in concurrent.futures.as_completed(futures):
            t, h, r, ts, hs, locs = fut.result()
            total += t
            healthy += h
            at_risk += r
            temp_sum += ts
            hr_sum += hs
            for k, v in locs.items():
                locations[k] = locations.get(k, 0) + v

    result = {
        "totalRecords": total,
        "healthy": healthy,
        "atRisk": at_risk,
        "avgTemperature": round(temp_sum / total, 2) if total > 0 else 0,
        "avgHeartbeat": round(hr_sum / total, 2) if total > 0 else 0,
        "locationBreakdown": locations
    }
    return respond(200, result)


# ============================================================
# POST /cattle — add new cattle record
# ============================================================

def handle_add_cattle(body):
    required = ["cattleId", "location", "age", "temperature", "heartbeat"]
    for field in required:
        if field not in body:
            return respond(400, {"message": f"Missing required field: {field}"})

    temperature = float(body["temperature"])
    heartbeat = float(body["heartbeat"])
    status = "Healthy" if temperature < 39.5 else "At Risk"
    timestamp = body.get("timestamp", datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S"))

    item = {
        "cattleId": body["cattleId"],
        "timestamp": timestamp,
        "location": body["location"],
        "age": Decimal(str(body["age"])),
        "temperature": Decimal(str(temperature)),
        "heartbeat": Decimal(str(heartbeat)),
        "status": status
    }

    table.put_item(Item=item)

    # 🚨 Trigger SNS Email Alert for At Risk Cattle 🚨
    if status == "At Risk" and sns_topic_arn:
        try:
            alert_message = (
                f"🚨 CRISIS ALERT: Cattle At Risk 🚨\n\n"
                f"Cattle ID: {item['cattleId']}\n"
                f"Location: {item['location']}\n"
                f"Time: {item['timestamp']}\n\n"
                f"⚠️ Suspicious Telemetry Data:\n"
                f"Temperature: {item['temperature']} °C (Critical threshold >= 39.5)\n"
                f"Heartbeat: {item['heartbeat']} bpm\n\n"
                f"Please dispatch veterinary assistance immediately."
            )
            sns_client.publish(
                TopicArn=sns_topic_arn,
                Subject=f"Farmlytics Alert: Cattle {item['cattleId']} is At Risk",
                Message=alert_message
            )
            print(f"Successfully published alert for {item['cattleId']}")
        except Exception as e:
            print(f"Failed to publish SNS alert: {str(e)}")

    return respond(201, {
        "message": "Cattle record created",
        "item": convert_decimal(item)
    })


# ============================================================
# DELETE /cattle?cattleId=X&timestamp=Y — delete a record
# ============================================================

def handle_delete_cattle(params):
    cattle_id = params.get("cattleId")
    timestamp = params.get("timestamp")

    if not cattle_id or not timestamp:
        return respond(400, {"message": "cattleId and timestamp are required"})

    table.delete_item(
        Key={
            "cattleId": cattle_id,
            "timestamp": timestamp
        }
    )

    return respond(200, {"message": f"Deleted {cattle_id} @ {timestamp}"})


# ============================================================
# POST /cattle/alert — manual alert dispatch from UI bell
# ============================================================

def handle_manual_alert(body):
    cattle_id = body.get("cattleId", "UNKNOWN")
    location = body.get("location", "Unknown")
    temperature = body.get("temperature", "N/A")
    heartbeat = body.get("heartbeat", "N/A")
    timestamp = body.get("timestamp", "N/A")
    status = body.get("status", "Unknown")

    if not sns_topic_arn:
        return respond(500, {"message": "SNS Topic ARN not configured"})

    try:
        alert_message = (
            f"MANUAL OVERRIDE ALERT\n\n"
            f"A farm operator has manually flagged the following cattle for immediate veterinary attention:\n\n"
            f"Cattle ID: {cattle_id}\n"
            f"Location: {location}\n"
            f"Time: {timestamp}\n\n"
            f"Telemetry Data:\n"
            f"Temperature: {temperature} C\n"
            f"Heartbeat: {heartbeat} bpm\n"
            f"Status: {status}\n\n"
            f"Please dispatch veterinary assistance immediately."
        )
        sns_client.publish(
            TopicArn=sns_topic_arn,
            Subject=f"MANUAL ALERT: Cattle {cattle_id} flagged by operator",
            Message=alert_message
        )
        return respond(200, {"message": f"Alert sent for {cattle_id}"})
    except Exception as e:
        print(f"Failed to publish manual SNS alert: {str(e)}")
        return respond(500, {"message": f"Failed to send alert: {str(e)}"})


# ============================================================
# PUT /cattle — full edit feature / auto compute status
# ============================================================

def handle_update_cattle(body):
    cattle_id = body.get("cattleId")
    timestamp = body.get("timestamp")

    if not cattle_id or not timestamp:
        return respond(400, {"message": "cattleId and timestamp are required for updates"})

    # Extract modifiable parameters
    location = body.get("location", "Unknown")
    age = body.get("age", 0)
    temperature = body.get("temperature", 38.0)
    heartbeat = body.get("heartbeat", 60)

    # AUTO-COMPUTE STATUS
    try:
        temp_val = float(temperature)
        hr_val = float(heartbeat)
    except Exception:
        temp_val = 38.0
        hr_val = 60.0

    status = "At Risk" if (temp_val >= 39.5 or hr_val < 40 or hr_val > 100) else "Healthy"

    update_expr = "SET #loc = :loc, age = :age, temperature = :temp, heartbeat = :hr, #st = :st"
    expr_names = {"#loc": "location", "#st": "status"}
    expr_vals = {
        ":loc": location,
        ":age": Decimal(str(age)),
        ":temp": Decimal(str(temperature)),
        ":hr": Decimal(str(heartbeat)),
        ":st": status
    }

    try:
        response = table.update_item(
            Key={
                "cattleId": cattle_id,
                "timestamp": timestamp
            },
            UpdateExpression=update_expr,
            ExpressionAttributeNames=expr_names,
            ExpressionAttributeValues=expr_vals,
            ReturnValues="ALL_NEW"
        )
        updated_item = response.get("Attributes", {})
    except Exception as e:
        return respond(500, {"message": f"DynamoDB Update Error: {str(e)}"})

    # AUTOMATIC SNS ALERTING IF BECOMES AT RISK
    if status == "At Risk" and sns_topic_arn:
        try:
            alert_message = (
                f"UPDATE NOTIFICATION\n\n"
                f"A farm operator has submitted updated telemetry that pushes this cattle into AT RISK status:\n\n"
                f"Cattle ID: {cattle_id}\n"
                f"Location: {location}\n"
                f"Time: {timestamp}\n\n"
                f"New Temperature: {temperature} C\n"
                f"New Heartbeat: {heartbeat} bpm\n"
                f"Auto-Computed Status: {status}\n\n"
                f"Please verify immediately."
            )
            sns_client.publish(
                TopicArn=sns_topic_arn,
                Subject=f"BIOMETRIC ALERT: Cattle {cattle_id} Status Change",
                Message=alert_message
            )
        except Exception as e:
            print(f"Failed to publish automatic SNS alert upon update: {str(e)}")

    return respond(200, {
        "message": "Cattle record updated and status automatically computed",
        "item": convert_decimal(updated_item)
    })


# ============================================================
# GET /cattle/recent-treated — recently healed cattle
# ============================================================

def handle_recent_treated(params):
    segment = int(params.get("segment", "0")) if params else 0
    total_segments = int(params.get("totalSegments", "1")) if params else 1

    try:
        all_items = []
        kwargs = {
            "FilterExpression": "attribute_exists(lastTreatedTimestamp)",
            "Segment": segment,
            "TotalSegments": total_segments
        }

        while True:
            resp = table.scan(**kwargs)
            all_items.extend(resp.get("Items", []))
            if "LastEvaluatedKey" not in resp:
                break
            kwargs["ExclusiveStartKey"] = resp["LastEvaluatedKey"]

        return respond(200, {
            "items": convert_decimal(all_items),
            "count": len(all_items),
            "segment": segment,
            "totalSegments": total_segments
        })
    except Exception as e:
        return respond(500, {"message": f"Error fetching treated cattle: {str(e)}"})


# ============================================================
# Lambda Handler — route dispatcher
# ============================================================

def process_dynamodb_stream(event):
    print(f"DEBUG Stream received {len(event.get('Records', []))} records")
    for record in event.get('Records', []):
        if record.get('eventName') in ('INSERT', 'MODIFY'):
            new_image = record.get('dynamodb', {}).get('NewImage', {})
            if not new_image: continue
            
            cattle_id = new_image.get('cattleId', {}).get('S')
            timestamp = new_image.get('timestamp', {}).get('S')
            
            # Safely parse numeric conditions handling 'N' or 'S' type
            try:
                temp_dict = new_image.get('temperature', {})
                hr_dict = new_image.get('heartbeat', {})
                
                temp_val = temp_dict.get('N') or temp_dict.get('S')
                hr_val = hr_dict.get('N') or hr_dict.get('S')
                
                if temp_val is None or hr_val is None:
                    print(f"Skipping stream update for {cattle_id} - missing temp/heartbeat fields in image")
                    continue
                    
                temperature = float(temp_val)
                heartbeat = float(hr_val)
            except (ValueError, TypeError, AttributeError) as e:
                print(f"Failed to parse numeric value for {cattle_id}: {e}")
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
            
        method = event.get("requestContext", {}).get("http", {}).get("method", "GET")
        raw_path = event.get("rawPath", event.get("path", ""))
        params = event.get("queryStringParameters") or {}

        # Handle OPTIONS for CORS preflight
        if method == "OPTIONS":
            return respond(200, {"message": "OK"})

        # Route dispatch
        if method == "POST" and "/cattle/alert" in raw_path:
            body = json.loads(event.get("body", "{}"))
            return handle_manual_alert(body)

        elif method == "POST" and "/cattle" in raw_path:
            body = json.loads(event.get("body", "{}"))
            return handle_add_cattle(body)

        elif method == "PUT" and "/cattle" in raw_path:
            body = json.loads(event.get("body", "{}"))
            return handle_update_cattle(body)

        elif method == "DELETE" and "/cattle" in raw_path:
            return handle_delete_cattle(params)

        elif method == "GET":
            if "/cattle/stats" in raw_path:
                return handle_stats(params)
            elif "/cattle/recent-treated" in raw_path:
                return handle_recent_treated(params)
            elif "/cattle/list" in raw_path:
                return handle_list_cattle(params)
            else:
                return handle_get_cattle(params)

        else:
            return respond(405, {"message": "Method not allowed"})

    except Exception as e:
        return respond(500, {"error": str(e)})
