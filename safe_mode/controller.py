import datetime

def activate_safe_mode(reason):
    log_entry = f"{datetime.datetime.now()} | EMERGENCY: {reason}\n"
    with open("safe_mode/audit.log", "a") as f:
        f.write(log_entry)
    print(f"!!! SAFE MODE ACTIVATED: {reason} !!!")
