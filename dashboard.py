import sqlite3
import time
import os
from rich.console import Console
from rich.table import Table
from rich.panel import Panel
from rich.layout import Layout

console = Console()

def get_stats():
    conn = sqlite3.connect('data/telemetry.db')
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM execution_results ORDER BY timestamp DESC LIMIT 10")
    logs = cursor.fetchall()
    cursor.execute("SELECT SUM(profit) FROM execution_results")
    total_val = cursor.fetchone()[0] or 0
    conn.close()
    return logs, total_val

while True:
    logs, total_val = get_stats()
    
    # Static rendering
    os.system('clear')
    
    table = Table(title="Live Telemetry Feed", expand=True)
    table.add_column("Intent Hash", style="cyan")
    table.add_column("Profit/Loss", style="green")
    table.add_column("Epoch", style="magenta")
    for row in logs:
        table.add_row(row[0][:8], f"${float(row[1]):,.2f}", str(row[4]))
    
    console.print(Panel(f"[bold green size=20]${total_val:,.2f}[/]", title="Total Portfolio Value"))
    console.print(table)
    
    time.sleep(1)
