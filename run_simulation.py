import time
import subprocess

def run_orchestration():
    print("--- AHA SIMULATION ENGINE INITIALIZED ---")
    try:
        while True:
            # 1. Update Telemetry
            subprocess.Popen(['python3', 'telemetry/listener.py'])
            
            # 2. Randomly Inject Adversarial Event (10% chance)
            import random
            if random.random() < 0.1:
                subprocess.run(['python3', 'simulation/adversary.py'])
                
            # 3. Perform Safety Audit
            subprocess.run(['python3', 'safe_mode/auditor.py'])
            
            time.sleep(5)
    except KeyboardInterrupt:
        print("\n--- SIMULATION HALTED BY ARCHITECT ---")

if __name__ == "__main__":
    run_orchestration()
