from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_home():
    response = client.get("/")
    assert response.status_code == 200
    body = response.json()
    assert body["application"] == "CloudPulse"
    assert "message" in body
    assert "version" in body


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "healthy"


def test_status():
    response = client.get("/api/status")
    assert response.status_code == 200
    body = response.json()
    assert 0 <= body["cpu_usage"] <= 100
    assert 0 <= body["memory_usage"] <= 100


def test_hello():
    response = client.get("/api/hello", params={"name": "Tester"})
    assert response.status_code == 200
    assert "Tester" in response.json()["message"]


def test_dashboard_page():
    response = client.get("/dashboard")
    assert response.status_code == 200
    assert "CloudPulse" in response.text


def test_error_endpoint_returns_500():
    response = client.get("/api/error", params={"rate": 1})
    assert response.status_code == 500


def test_metrics():
    client.get("/api/hello")
    response = client.get("/metrics")
    assert response.status_code == 200
    assert "cloudpulse_requests_total" in response.text
    assert 'endpoint="/api/hello"' in response.text
    assert "cloudpulse_request_latency_seconds" in response.text
    assert "cloudpulse_cpu_usage_percent" in response.text
