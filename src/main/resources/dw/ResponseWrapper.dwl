%dw 2.0

/**
 * ResponseWrapper (sapi-vacaciones) — patrón `result` estándar del servicio de vacaciones.
 * Uso: import resultOk, resultError from dw::ResponseWrapper
 *
 * Formato:
 * {
 *   "data": { "response": <payload> },
 *   "meta": { "status": "SUCCESS"|"ERROR", "time_elapsed": "123ms", "id_transaction": "vacaciones_v1_<uuid>" }
 * }
 * En error el payload suele ser { error: {...} } → queda data.response.error.{...}.
 */

fun elapsed(startTime) =
    ((now() - startTime) as Number {unit: "milliseconds"}) as String ++ "ms"

fun result(responsePayload, startTime, txnId, status) = {
    "data": {
        "response": responsePayload
    },
    "meta": {
        "status": status,
        "time_elapsed": elapsed(startTime),
        "id_transaction": "vacaciones_v1_" ++ (txnId default uuid())
    }
}
fun resultOk(responsePayload, startTime, txnId) = result(responsePayload, startTime, txnId, "SUCCESS")
fun resultOk(responsePayload, startTime)        = result(responsePayload, startTime, null, "SUCCESS")
fun resultError(responsePayload, startTime, txnId) = result(responsePayload, startTime, txnId, "ERROR")
fun resultError(responsePayload, startTime)        = result(responsePayload, startTime, null, "ERROR")
