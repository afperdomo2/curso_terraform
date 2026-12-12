# Handler de una Lambda invocada por API Gateway HTTP API (payload 2.0).
# event["queryStringParameters"] trae los parámetros de la URL: ?name=Felipe
import json


def lambda_handler(event, context):
    params = event.get("queryStringParameters") or {}
    name = params.get("name", "mundo")

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"message": f"Hola, {name}"}, ensure_ascii=False),
    }
