"""Prometheus metrics for CloudPulse.

All metric names start with ``cloudpulse_`` so they are easy to find in
Prometheus and Grafana.
"""

import time

import psutil
from prometheus_client import Counter, Gauge, Histogram, Info

START_TIME = time.time()

REQUEST_COUNT = Counter(
    "cloudpulse_requests_total",
    "Total HTTP requests handled by CloudPulse",
    ["method", "endpoint", "status"],
)

REQUEST_LATENCY = Histogram(
    "cloudpulse_request_latency_seconds",
    "Time spent processing an HTTP request",
    ["endpoint"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0),
)

CPU_USAGE = Gauge("cloudpulse_cpu_usage_percent", "CPU usage percentage")
MEMORY_USAGE = Gauge("cloudpulse_memory_usage_percent", "Memory usage percentage")
PROCESS_MEMORY = Gauge(
    "cloudpulse_process_memory_bytes", "Resident memory used by the CloudPulse process"
)
UPTIME = Gauge("cloudpulse_uptime_seconds", "Seconds since CloudPulse started")

APP_INFO = Info("cloudpulse_app", "CloudPulse application information")

_process = psutil.Process()


def uptime_seconds() -> float:
    return round(time.time() - START_TIME, 2)


def collect_system_metrics(cpu_interval: float = 0.1) -> dict:
    """Read CPU/memory figures, update the gauges and return the values."""
    cpu = psutil.cpu_percent(interval=cpu_interval)
    memory = psutil.virtual_memory().percent
    CPU_USAGE.set(cpu)
    MEMORY_USAGE.set(memory)
    PROCESS_MEMORY.set(_process.memory_info().rss)
    UPTIME.set(uptime_seconds())
    return {"cpu_usage": cpu, "memory_usage": memory, "uptime": uptime_seconds()}
