%dw 2.0
/**
 * FirebaseCredentials: único punto donde se lee la cuenta de servicio de Firebase (JSON en Base64).
 *
 * En TODOS los ambientes el Base64 llega partido en 4 propiedades, pasadas como argumento:
 *   firebase.credentials.parte1..parte4   → se concatenan en orden
 *   - Local / QA (Anypoint Studio): VM arguments → -M-Dfirebase.credentials.parteN="..."
 *   - Runtime Manager: propiedades de la aplicación firebase.credentials.parteN
 *
 * Cada parte se busca con prefijo secure:: y sin prefijo. Están declaradas en
 * mule-artifact.json → secureProperties para que Runtime Manager oculte su valor.
 *
 * Se usa p() y no ${...}: si una parte no existe, p() regresa null y la app despliega igual;
 * el error solo aparece al enviar un push, con un mensaje claro.
 *
 * Uso:
 *   import dw::FirebaseCredentials
 *   FirebaseCredentials::base64()
 */
import fail, try from dw::Runtime

// Lee una propiedad; si no existe (o el proveedor lanza error) regresa null
fun readProp(key: String) = try(() -> p(key)).result default null

fun prop(name: String): String | Null = do {
    var v = readProp("secure::" ++ name) default readProp(name)
    ---
    if (v == null) null
    else if (trim(v as String) == "") null
    else trim(v as String)
}

fun base64(): String = do {
    var names   = (1 to 4) map ("firebase.credentials.parte" ++ ($ as String))
    var parts   = names map prop($)
    var missing = names filter ((n, i) -> parts[i] == null)
    ---
    if (isEmpty(missing)) (parts joinBy "")
    else fail("Credenciales de Firebase incompletas: faltan " ++ (missing joinBy ", "))
}
