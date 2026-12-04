"""CloudPulse FastAPI application."""

import asyncio
import os
import random
import time
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import HTMLResponse, Response
from prometheus_client import CONTENT_TYPE_LATEST, generate_latest

from app import __version__
from app.metrics import (
    APP_INFO,
    REQUEST_COUNT,
    REQUEST_LATENCY,
    collect_system_metrics,
    uptime_seconds,
)

APP_VERSION = os.getenv("APP_VERSION", __version__)
ENVIRONMENT = os.getenv("APP_ENV", "local")
COLLECT_INTERVAL = float(os.getenv("METRICS_COLLECT_INTERVAL", "5"))
TEMPLATE = Path(__file__).parent / "templates" / "index.html"

APP_INFO.info({"version": APP_VERSION, "environment": ENVIRONMENT})


async def _collect_forever() -> None:
    """Refresh CPU and memory gauges in the background, so Grafana has data
    even when nobody calls /api/status."""
    while True:
        await asyncio.to_thread(collect_system_metrics, 0.5)
        await asyncio.sleep(COLLECT_INTERVAL)


@asynccontextmanager
async def lifespan(_: FastAPI):
    task = asyncio.create_task(_collect_forever())
    yield
    task.cancel()


app = FastAPI(
    title="CloudPulse",
    description="Automated deployment and infrastructure health monitoring demo",
    version=APP_VERSION,
    lifespan=lifespan,
)


@app.middleware("http")
async def monitor_requests(request: Request, call_next):
    start = time.perf_counter()
    status = 500
    try:
        response = await call_next(request)
        status = response.status_code
        return response
    finally:
        # Use the route template (e.g. /api/hello) rather than the raw URL so
        # random paths can't create thousands of metric series.
        route = request.scope.get("route")
        endpoint = getattr(route, "path", "unmatched")
        if endpoint != "/metrics":
            REQUEST_COUNT.labels(request.method, endpoint, str(status)).inc()
            REQUEST_LATENCY.labels(endpoint).observe(time.perf_counter() - start)


@app.get("/")
def home():
    return {
        "application": "CloudPulse",
        "message": "CloudPulse is running",
        "status": "running",
        "version": APP_VERSION,
        "environment": ENVIRONMENT,
        "pod": os.getenv("HOSTNAME", "local"),
        "endpoints": ["/health", "/api/status", "/api/hello", "/metrics", "/dashboard", "/docs"],
    }


@app.get("/dashboard", response_class=HTMLResponse)
def dashboard():
    return TEMPLATE.read_text(encoding="utf-8")


@app.get("/health")
def health():
    return {"status": "healthy", "uptime": uptime_seconds()}


@app.get("/api/status")
def system_status():
    stats = collect_system_metrics()
    stats.update({"version": APP_VERSION, "pod": os.getenv("HOSTNAME", "local")})
    return stats


@app.get("/api/hello")
def hello(name: str = "DevOps"):
    return {"message": f"Hello, {name}! Greetings from CloudPulse.", "version": APP_VERSION}


@app.get("/api/slow")
def slow(seconds: float = 1.0):
    """Demo endpoint: makes latency visible in Grafana."""
    seconds = max(0.0, min(seconds, 5.0))
    time.sleep(seconds)
    return {"slept": seconds}


@app.get("/api/error")
def error(rate: float = 1.0):
    """Demo endpoint: returns HTTP 500 so error rates show up in Grafana."""
    if random.random() < rate:
        raise HTTPException(status_code=500, detail="Simulated failure")
    return {"status": "ok"}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
