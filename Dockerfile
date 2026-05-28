
# =========================
# Stage 1: Build Next.js frontend
# =========================
FROM --platform=linux/amd64 node:22-alpine AS frontend-builder

WORKDIR /app

# Copy package files first for caching
COPY package*.json ./

# Install dependencies
RUN npm ci

# Copy project files
COPY . .

# Clerk public key
ARG NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY
ENV NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY=$NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY

# Build Next.js static export
RUN npm run build


# =========================
# Stage 2: Python + FastAPI + Lambda
# =========================
FROM --platform=linux/amd64 python:3.12-slim

WORKDIR /app

# Install Lambda Web Adapter
COPY --from=public.ecr.aws/awsguru/aws-lambda-adapter:0.9.1 \
    /lambda-adapter \
    /opt/extensions/lambda-adapter

# Environment variables
ENV PORT=8000
ENV AWS_LWA_INVOKE_MODE=response_stream

# Install Python dependencies
COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

# Copy FastAPI server
COPY api/server.py .

# Copy Next.js static files
COPY --from=frontend-builder /app/out ./static

# Healthcheck
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')"

# Expose FastAPI port
EXPOSE 8000

# Start FastAPI server
CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--port", "8000"]

