import json
import boto3
import os
import random
import time
from decimal import Decimal
from datetime import datetime

dynamodb = boto3.resource('dynamodb')
TABLE_NAME = os.environ['TABLE_NAME']
table = dynamodb.Table(TABLE_NAME)


def lambda_handler(event, context):
    """
    Cattle Health Simulator — triggered by EventBridge every 1 minute.
    Randomly shuffles 300-500 cattle between Healthy and At Risk
    to simulate a living, breathing farm environment.
    """
    print("=== SIMULATOR TRIGGERED ===")

    # Step 1: Scan all cattle from the table
    all_items = []
    scan_kwargs = {'ProjectionExpression': 'cattleId, #ts, #st, temperature, heartbeat, #loc, age',
                   'ExpressionAttributeNames': {'#ts': 'timestamp', '#st': 'status', '#loc': 'location'}}

    while True:
        response = table.scan(**scan_kwargs)
        all_items.extend(response.get('Items', []))
        if 'LastEvaluatedKey' not in response:
            break
        scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

    total = len(all_items)
    if total == 0:
        print("No cattle found in table")
        return {"message": "No cattle to simulate"}

    # Step 2: Pick 300-500 random cattle to mutate
    shuffle_count = min(random.randint(300, 500), total)
    selected = random.sample(all_items, shuffle_count)

    # Step 3: Decide how many go At Risk vs Healthy (random ratio each cycle)
    risk_ratio = random.uniform(0.15, 0.55)  # 15% to 55% become At Risk
    risk_count = int(shuffle_count * risk_ratio)
    heal_count = shuffle_count - risk_count

    random.shuffle(selected)
    to_risk = selected[:risk_count]
    to_heal = selected[risk_count:]

    now_str = datetime.utcnow().strftime('%Y-%m-%d %H:%M:%S')
    mutations = 0

    # Step 4: Batch update — make some sick, heal some
    with table.batch_writer() as batch:
        for item in to_risk:
            new_temp = Decimal(str(round(random.uniform(39.5, 41.5), 1)))
            new_hr = Decimal(str(random.randint(100, 130)))
            old_status = item.get('status', 'Healthy')

            batch.put_item(Item={
                'cattleId': item['cattleId'],
                'timestamp': item['timestamp'],
                'temperature': new_temp,
                'heartbeat': new_hr,
                'status': 'At Risk',
                'location': item.get('location', 'Unknown'),
                'age': item.get('age', Decimal('5')),
            })
            mutations += 1

        for item in to_heal:
            new_temp = Decimal(str(round(random.uniform(37.5, 39.0), 1)))
            new_hr = Decimal(str(random.randint(55, 90)))
            old_status = item.get('status', 'Healthy')

            put_item = {
                'cattleId': item['cattleId'],
                'timestamp': item['timestamp'],
                'temperature': new_temp,
                'heartbeat': new_hr,
                'status': 'Healthy',
                'location': item.get('location', 'Unknown'),
                'age': item.get('age', Decimal('5')),
            }

            # Track recently treated: was At Risk, now Healthy
            if old_status == 'At Risk':
                put_item['lastTreatedTimestamp'] = now_str

                # Store ailment history for Problem & Cure display
                old_temp = float(item.get('temperature', 0))
                old_hr = float(item.get('heartbeat', 0))
                
                # Diagnose the problem
                problems = []
                if old_temp >= 39.5:
                    problems.append(f'High Fever ({old_temp}°C)')
                if old_hr > 100:
                    problems.append(f'Tachycardia ({int(old_hr)} bpm)')
                elif old_hr < 40:
                    problems.append(f'Bradycardia ({int(old_hr)} bpm)')
                
                put_item['previousTemp'] = item.get('temperature', Decimal('0'))
                put_item['previousHeartbeat'] = item.get('heartbeat', Decimal('0'))
                put_item['ailment'] = ', '.join(problems) if problems else 'Abnormal Vitals'
                put_item['cure'] = f'Temp normalized to {new_temp}°C, HR stabilized to {new_hr} bpm'

            batch.put_item(Item=put_item)
            mutations += 1

    summary = (f"Simulation complete: {mutations} cattle mutated "
               f"({risk_count} → At Risk, {heal_count} → Healthy) "
               f"out of {total} total")
    print(summary)

    return {"message": summary}
