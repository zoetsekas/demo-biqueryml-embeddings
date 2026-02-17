FROM python:3.11-slim

WORKDIR /app

# Copy requirements first to leverage cache
COPY docker/requirements.txt /app/requirements.txt

# Install dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy the entire project to the container
COPY . /app

# Set the entrypoint to run the main script
ENTRYPOINT ["python", "scripts/main.py"]
