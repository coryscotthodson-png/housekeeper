def analyze_drift(simulated_price, actual_price):
    # This detects if your "Real" results are diverging from your "Simulated" expectations
    threshold = 0.01  # 1% allowed drift
    deviation = abs(simulated_price - actual_price) / simulated_price
    
    if deviation > threshold:
        return "DRIFT_DETECTED: HALTING OPERATIONS"
    return "HEALTHY"

# Simple test of the logic
if __name__ == "__main__":
    status = analyze_drift(100.0, 105.0)
    print(f"System status: {status}")
