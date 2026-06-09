import sqlite3
import time
import random
import os

# Ensure data dir exists
if not os.path.exists('data'):
    os.makedirs('data')

db = sqlite3.connect('data/telemetry.db')
cursor = db.cursor()
cursor.execute("CREATE TABLE IF NOT EXISTS execution_results (intent TEXT, profit REAL, gas REAL, status INTEGER, timestamp INTEGER)")
db.commit()

print("Observer started: Telemetry linked to data/telemetry.db")

while True:
    market_state = random.choice(['BULL', 'BEAR', 'CRASH'])
    profit = random.randint(100, 5000) if market_state != 'CRASH' else random.randint(-2000, 100)
    
    cursor.execute("INSERT INTO execution_results VALUES (?, ?, ?, ?, ?)", 
                   ("0x" + "".join([random.choice('0123456789abcdef') for _ in range(10)]), float(profit), 50.0, 1, int(time.time())))
    db.commit()
    time.sleep(3)
