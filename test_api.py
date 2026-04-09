import time, requests, concurrent.futures

def fetch_segment(i):
    url = f'https://mm08xwsy4i.execute-api.ap-south-1.amazonaws.com/cattle/list?segment={i}&totalSegments=20'
    r = requests.get(url)
    return r.json().get('items', []) if r.status_code == 200 else []

print("Fetching chunks in parallel...")
start = time.time()

all_items = []
with concurrent.futures.ThreadPoolExecutor(max_workers=20) as executor:
    futures = [executor.submit(fetch_segment, i) for i in range(20)]
    for fut in concurrent.futures.as_completed(futures):
        all_items.extend(fut.result())

duration = time.time() - start

print(f"Time: {duration:.2f}s")
print(f"Total Combined Items: {len(all_items)}")
