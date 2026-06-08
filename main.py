import sqlite3
from drift_watchdog.detector import analyze_drift
from safe_mode.controller import activate_safe_mode

def main():
    conn = sqlite3.connect('telemetry/telemetry.db')
    cursor = conn.cursor()
    cursor.execute("SELECT profit FROM execution_results ORDER BY timestamp DESC LIMIT 1")
    row = cursor.fetchone()
    
    if row:
        actual_profit = int(row[0])
        status = analyze_drift(2000, actual_profit)
        
        if "HALTING" in status:
            activate_safe_mode(status)
        else:
            print(f"System status: {status} | Profit: {actual_profit}")

if __name__ == "__main__":
    main()
