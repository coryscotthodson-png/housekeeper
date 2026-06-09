import time

def get_market_decision(state):
    logic = {
        'BULL': 500.00,
        'BEAR': -200.00,
        'CRASH': -5000.00
    }
    decision = logic.get(state, 0.0)
    
    # Log the strategy decision for later auditing
    with open('strategy_performance.log', 'a') as f:
        f.write(f"{time.time()} | State: {state} | Result: {decision}\n")
        
    return decision
