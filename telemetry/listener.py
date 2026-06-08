import sqlite3
import time
import random

# 1. Setup SQLite Database
db = sqlite3.connect('telemetry/telemetry.db')
cursor = db.cursor()
cursor.execute('''CREATE TABLE IF NOT EXISTS execution_results 
                  (intent_hash TEXT, profit TEXT, gas_used INTEGER, reason_code INTEGER, timestamp INTEGER)''')
db.commit()

print("Observer started (MOCK MODE). Generating fake events...")

# 2. Infinite Loop to simulate blockchain events
while True:
    fake_intent = "0x" + "".join([random.choice('0123456789abcdef') for _ in range(32)])
    fake_profit = str(random.randint(100, 5000))
    fake_gas = random.randint(20000, 150000)
    fake_reason = 0
    
    cursor.execute("INSERT INTO execution_results VALUES (?, ?, ?, ?, ?)", 
                   (fake_intent, fake_profit, fake_gas, fake_reason, int(time.time())))
    db.commit()
    
    print(f"Logged event: {fake_intent} | Profit: {fake_profit}")
    time.sleep(5)
