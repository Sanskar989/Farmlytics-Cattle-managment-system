import boto3
import random
import uuid
import time
import argparse
from decimal import Decimal
from datetime import datetime, timezone, timedelta

def generate_telemetry(table_name, num_records=30000):
    dynamodb = boto3.resource('dynamodb', region_name='ap-south-1')
    table = dynamodb.Table(table_name)

    locations = ["Barn A - Sector 1", "Barn A - Sector 2", "Field North", "Field South", "Maternity Ward", "Medical Paddock", "Open Pasture"]
    
    print(f"Starting extremely fast batch insertion of {num_records} synthetic IoT records into {table_name}...")
    
    start_time = time.time()
    
    with table.batch_writer() as batch:
        for i in range(num_records):
            # Roll random biometrics
            # 85% healthy (37.5 to 39.4), 15% at risk (39.5 to 41.5)
            is_healthy = random.random() < 0.85
            if is_healthy:
                temp = round(random.uniform(37.5, 39.4), 1)
                hr = random.randint(60, 95)
            else:
                temp = round(random.uniform(39.5, 41.5), 1)
                hr = random.randint(95, 125)

            status = "Healthy" if temp < 39.5 else "At Risk"
            
            # Scatter timestamps across the last 3 hours to demonstrate time-sorting
            time_offset = random.randint(0, 10800)
            timestamp = (datetime.now(timezone.utc) - timedelta(seconds=time_offset)).strftime("%Y-%m-%d %H:%M:%S")

            item = {
                "cattleId": f"CATTLE_{str(uuid.uuid4())[:8].upper()}",
                "timestamp": timestamp,
                "location": random.choice(locations),
                "age": Decimal(str(round(random.uniform(1.0, 12.0), 1))),
                "temperature": Decimal(str(temp)),
                "heartbeat": Decimal(str(hr)),
                "status": status
            }
            batch.put_item(Item=item)
            
            if i > 0 and i % 200 == 0:
                print(f"  -> Successfully pushed {i} records to AWS...")

    duration = time.time() - start_time
    print(f"[DONE] Successfully injected {num_records} dynamic records in {round(duration, 2)} seconds!")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Seed DynamoDB with synthetic cattle telemetry data")
    parser.add_argument("--table", default="FarmlyticsCattleTelemetry", help="DynamoDB table name")
    parser.add_argument("--count", type=int, default=30000, help="Number of records to inject")
    args = parser.parse_args()
    generate_telemetry(args.table, args.count)

