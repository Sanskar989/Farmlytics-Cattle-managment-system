import boto3
from datetime import datetime, timedelta

client = boto3.client('logs', region_name='ap-south-1')
log_group = '/aws/lambda/farmlytics-eks-cluster-cattle-query'

# Last 10 minutes
start_time = int((datetime.now() - timedelta(minutes=10)).timestamp() * 1000)

try:
    response = client.filter_log_events(
        logGroupName=log_group,
        startTime=start_time,
        filterPattern='?ERROR ?Traceback ?Exception ?Error'
    )
    for event in response.get('events', []):
        print(f"[{event['timestamp']}] {event['message'].strip()}")
    print("Done fetching error logs.")
except Exception as e:
    print(f"Failed to fetch logs: {e}")
