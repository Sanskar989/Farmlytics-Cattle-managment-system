import urllib.request
import json
import boto3
import time
from decimal import Decimal

table = boto3.resource('dynamodb', region_name='ap-south-1').Table('FarmlyticsCattleTelemetry')

with open('frontend/js/app.js', 'r', encoding='utf-8') as f:
    api_lines = [line for line in f if 'const API_URL' in line]
    if api_lines:
        api_url = api_lines[0].split('"')[1] + '/cattle'
    else:
        api_url = 'https://tlq2fcdy92.execute-api.ap-south-1.amazonaws.com/cattle'

# Reset
table.update_item(
    Key={'cattleId': 'CATTLE_TEST', 'timestamp': '2026-03-25 12:00:00'},
    UpdateExpression='SET #loc=:loc, age=:a, temperature=:t, heartbeat=:h, #st=:s',
    ExpressionAttributeNames={'#loc': 'location', '#st': 'status'},
    ExpressionAttributeValues={':loc': 'Barn A', ':a': Decimal('5'), ':t': Decimal('38.0'), ':h': Decimal('60'), ':s': 'Healthy'}
)
time.sleep(1)

req = urllib.request.Request(api_url, method='PUT', data=json.dumps({
    'cattleId': 'CATTLE_TEST',
    'timestamp': '2026-03-25 12:00:00',
    'location': 'Barn A',
    'age': 5,
    'temperature': 40,
    'heartbeat': 75
}).encode('utf-8'), headers={'Content-Type': 'application/json'})

try:
    with urllib.request.urlopen(req) as response:
        print('API Response:', response.read().decode('utf-8'))
except Exception as e:
    print('API Error:', e)
    
time.sleep(2)
res = table.get_item(Key={'cattleId': 'CATTLE_TEST', 'timestamp': '2026-03-25 12:00:00'})
print('DB Final Item:', res.get('Item'))
