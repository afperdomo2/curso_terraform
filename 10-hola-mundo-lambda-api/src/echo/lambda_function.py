# Handler de una Lambda invocada por API Gateway HTTP API (payload 2.0).
# Recibe un JSON en el body: {"name": "Felipe"} y devuelve un eco.
import json


def _response(status_code, payload):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(payload, ensure_ascii=False),
    }


def lambda_handler(event, context):
    try:
        payload = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return _response(400, {"error": "JSON inválido"})

    if not isinstance(payload, dict):
        return _response(400, {"error": "Se esperaba un objeto JSON"})

    name = payload.get("name", "anónimo")
    return _response(200, {"message": f"Eco: {name}"})
