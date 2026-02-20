import subprocess
import sys

cmd = [
    "gcloud",
    "ai",
    "endpoints",
    "deploy-model",
    "tei-embeddings-ep",
    "--model=4967275775431540736",
    "--region=us-central1",
    "--project=trading-477516",
    "--display-name=tei-embeddings-python-test",
    "--machine-type=g2-standard-4",
    "--accelerator=count=1,type=nvidia-l4",
    "--min-replica-count=1",
    "--max-replica-count=1",
    "--traffic-split=0=100",
]

print(f"Running command: {' '.join(cmd)}")
result = subprocess.run(cmd, capture_output=True, text=True, shell=True)

print("STDOUT:", result.stdout)
print("STDERR:", result.stderr)
sys.exit(result.returncode)
