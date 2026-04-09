"""
Bulk load cattle_farmlytics_dataset.csv into DynamoDB FarmlyticsCattleTelemetry table.
Uses batch_write_item for maximum throughput (25 items per batch).
"""

import csv
import boto3
import sys
import time
from decimal import Decimal

# Configuration
CSV_FILE = r"C:\Users\Minfy\Downloads\cattle_farmlytics_dataset.csv"
TABLE_NAME = "FarmlyticsCattleTelemetry"
REGION = "ap-south-1"
BATCH_SIZE = 25  # DynamoDB max batch size

dynamodb = boto3.resource("dynamodb", region_name=REGION)
table = dynamodb.Table(TABLE_NAME)


def load_csv():
    """Read CSV and return list of items."""
    items = []
    with open(CSV_FILE, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            items.append({
                "cattleId": row["cattleId"],
                "timestamp": row["timestamp"],
                "location": row["location"],
                "age": Decimal(str(row["age"])),
                "temperature": Decimal(str(row["temperature"])),
                "heartbeat": Decimal(str(row["heartbeat"])),
                "status": row["status"],
            })
    return items


def batch_write(items):
    """Write items to DynamoDB in batches of 25."""
    total = len(items)
    written = 0
    failed = 0
    start_time = time.time()

    print(f"Starting bulk load of {total} records into {TABLE_NAME}...")
    print(f"Region: {REGION}")
    print("-" * 60)

    with table.batch_writer() as batch:
        for i, item in enumerate(items):
            try:
                batch.put_item(Item=item)
                written += 1
            except Exception as e:
                failed += 1
                print(f"  ERROR on record {i+1} ({item['cattleId']}): {e}")

            # Progress update every 1000 records
            if (i + 1) % 1000 == 0:
                elapsed = time.time() - start_time
                rate = (i + 1) / elapsed if elapsed > 0 else 0
                print(f"  Progress: {i+1}/{total} ({(i+1)/total*100:.1f}%) | "
                      f"Rate: {rate:.0f} records/sec")

    elapsed = time.time() - start_time
    print("-" * 60)
    print(f"DONE! Written: {written} | Failed: {failed} | Time: {elapsed:.1f}s")
    print(f"Average rate: {written/elapsed:.0f} records/sec")


if __name__ == "__main__":
    print("=" * 60)
    print("  Farmlytics Cattle Dataset Bulk Loader")
    print("=" * 60)

    # Load CSV
    items = load_csv()
    print(f"Loaded {len(items)} records from CSV")

    # Quick preview
    print(f"\nSample record:")
    for k, v in items[0].items():
        print(f"  {k}: {v}")
    print()

    # Write to DynamoDB
    batch_write(items)
