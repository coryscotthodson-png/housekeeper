def format_currency(value):
    return f"${value:,.2f}"

def analyze_drift(simulated_price, actual_price):
    threshold = 0.01  # 1%
    deviation = abs(simulated_price - actual_price) / simulated_price
    
    if deviation > threshold:
        return "DRIFT_DETECTED: HALTING OPERATIONS"
    return "HEALTHY"

if __name__ == "__main__":
    # Test with currency
    print(f"Target: {format_currency(2000)} | Actual: {format_currency(1875)}")
