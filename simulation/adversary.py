import sqlite3
import time

def inject_chaos():
    # Simulate a systemic failure or "Black Swan" event
    conn = sqlite3.connect('data/telemetry.db')
    cursor = conn.cursor()
    cursor.execute("INSERT INTO execution_results VALUES (?, ?, ?, ?, ?)", 
                   ("0xBLACK_SWAN", -50000.00, 0, 0, int(time.time())))
    conn.commit()
    conn.close()
    print("CRITICAL: Black Swan event injected.")

if __name__ == "__main__":
    inject_chaos()
