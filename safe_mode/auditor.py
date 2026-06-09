import sqlite3
import os

def run_audit():
    conn = sqlite3.connect('data/telemetry.db')
    cursor = conn.cursor()
    cursor.execute("SELECT profit FROM execution_results ORDER BY timestamp DESC LIMIT 1")
    latest = cursor.fetchone()
    
    # Cast to float to prevent TypeError
    if latest and float(latest[0]) < -10000:
        with open('emergency_log.txt', 'a') as f:
            f.write(f"ALERT: Systemic failure detected. Profit: {latest[0]}\n")
        print("SAFE MODE: Emergency threshold breached. Audit logged.")
    conn.close()

if __name__ == "__main__":
    run_audit()
