# Karate Demoblaze Auth Testing

Suite de pruebas automatizadas de API usando **Karate DSL** sobre **Maven**, que cubre los flujos de autenticación (signup y login) de la API pública de [Demoblaze](https://api.demoblaze.com).

---

## Estructura del Proyecto

```text
.mvn/                                       # Configuración de Maven Wrapper
mvnw / mvnw.cmd                             # Ejecutables de Maven Wrapper
src/test/java/
├── karate-config.js                        # URL base, callSingle y configuración global
├── data/
│   ├── signup-request.json                 # Payload base para registro de usuario
│   └── login-request.json                  # Payload base para inicio de sesión
├── features/
│   ├── setup/
│   │   ├── create-user.feature             # Setup: crea un usuario único (invocado vía callSingle)
│   │   └── cleanup-user.feature            # Cleanup stub: documenta limitación de la API pública
│   ├── auth/
│   │   ├── auth-lifecycle.feature          # Escenarios positivos: signup y login exitosos
│   │   └── auth-negative.feature           # Escenarios negativos: duplicado y Scenario Outline de login incorrecto
│   └── AuthRunner.java                     # Runner JUnit5 con ejecución paralela
```

---

## 1. Prerequisitos

- Maquina local con el sistema operativo macOS, Windows o Linux
- IDE VS Code, IntelliJ IDEA o Eclipse
- JDK versión 17+ (debe estar en la variable de entorno)
- Acceso a `https://api.demoblaze.com`

## 2. Comandos de instalación

> **Nota:** El proyecto incluye Maven Wrapper, por lo que no es necesario tener Maven instalado globalmente.

- `./mvnw clean install -DskipTests` (Mac/Linux) o `.\mvnw.cmd clean install -DskipTests` (Windows) para descargar dependencias.

---

## Ejecución

```bash
# ==========================================
# MAC / LINUX (Bash / Zsh)
# ==========================================

# Ejecutar TODO el entorno de pruebas
./mvnw test

# Ejecutar por tags específicos
./mvnw test -Dkarate.options="--tags @signup"
./mvnw test -Dkarate.options="--tags @login"
./mvnw test -Dkarate.options="--tags @auth"
./mvnw test -Dkarate.options="--tags @negative"

# ==========================================
# WINDOWS (PowerShell)
# Nota: Es obligatorio encerrar el parámetro -D entre comillas completas
# ==========================================

# Ejecutar TODO el entorno de pruebas
.\mvnw.cmd test

# Ejecutar por tags específicos
.\mvnw.cmd test "-Dkarate.options=--tags @signup"
.\mvnw.cmd test "-Dkarate.options=--tags @login"
.\mvnw.cmd test "-Dkarate.options=--tags @auth"
.\mvnw.cmd test "-Dkarate.options=--tags @negative"
```

---

## Patrón: `callSingle` para mitigar acumulación de usuarios

La API pública de Demoblaze no tiene endpoint de eliminación de usuarios, por lo que cada ejecución de la suite genera usuarios que quedan acumulados en la plataforma.  
Para mitigarlo, `karate-config.js` usa `karate.callSingle()` que crea **un único usuario compartido por suite**:

```javascript
// karate-config.js
var sharedUser = karate.callSingle('classpath:features/setup/create-user.feature', config);
config.sharedUsername = sharedUser.createdUsername;
config.sharedPassword = sharedUser.createdPassword;
```

Los escenarios que necesitan un usuario pre-existente (login, duplicate signup, wrong password) consumen directamente `sharedUsername` y `sharedPassword`, sin llamar a `create-user.feature` por cuenta propia.

| Antes (por escenario) | Después (callSingle) |
|---|---|
| 4 usuarios creados por ejecución | 2 usuarios por ejecución |
| Acoplamiento: setup duplicado en cada scenario | Setup centralizado y aislado |

El estado de la estrategia de cleanup está documentado en `setup/cleanup-user.feature` (`@ignore`).

---

## Patrón: Scenario Outline para parametrización explícita

Los escenarios negativos de login usan `Scenario Outline` con tabla `Examples` para cubrir múltiples casos con datos explícitos:

```gherkin
Scenario Outline: Login con <caso> – password incorrecto

  * def loginRequest =
    """
    { "username": "#(sharedUsername)", "password": "<wrongPwd>" }
    """
  ...
  * match response == { "errorMessage": "Wrong password." }

  Examples:
    | caso                 | wrongPwd        |
    | contraseña errónea   | WrongPass_999   |
    | contraseña numérica  | 99999999        |
```

Esto convierte un único escenario en N iteraciones independientes, cada una reportada por separado en el HTML.

---

## Validaciones de calidad aplicadas

### Headers de respuesta

La API de Demoblaze opera sobre **HTTP/2**, que normaliza los headers a minúsculas. La validación usa `content-type` (lowercase):

```gherkin
* match responseHeaders['content-type'][0] contains 'application/json'
```

> Nota técnica: en HTTP/2, `Content-Type` se transmite como `content-type`. Usar `Content-Type` (Pascal Case) no daría match porque Karate almacena el header tal como lo retorna el servidor.

### Tiempo de respuesta

```gherkin
* assert responseTime < 5000
```

Garantiza que ningún endpoint supere los 5 segundos bajo condiciones normales.

### Formato del token Auth_token

El token de autenticación del login se valida en longitud y estructura base64:

```gherkin
* def tokenRaw  = response.split('Auth_token:')[1].trim()
* def tokenPart = tokenRaw.split('"').join('')   # limpia comilla de cierre del JSON primitivo
* assert tokenPart.length() > 10
* match tokenPart == '#regex [A-Za-z0-9+/=_-]+'
```

> Nota técnica: Karate 1.x puede preservar la comilla de cierre JSON cuando el body es un string primitivo. El `split('"').join('')` elimina ese artefacto antes de validar el charset base64.

---

## Por qué `username` único con UUID

```gherkin
* def uid      = java.util.UUID.randomUUID() + ''
* def username = 'user-' + uid.substring(0, 8)
```

Demoblaze rechaza registros de usuarios que ya existen. Con username generado a partir de UUID cada test opera sobre una cuenta independiente, garantizando aislamiento total en ejecución paralela (`parallel(5)`).

---

## Por qué los `print`

Los `* print` hacen visibles las entradas y salidas clave directamente en el reporte HTML:

```text
[print] >>> [create-user] username generado: user-56e53166 | password: TestPass123
[print] >>> [signup] POST /signup ENTRADA ? username: user-56e53166 | password: TestPass123
[print] >>> [signup] POST /signup SALIDA  ? response: ""
[print] >>> [login] POST /login ENTRADA ? username: user-56e53166 | password: TestPass123
[print] >>> [login] POST /login SALIDA  ? response: "Auth_token: dXNlci01NmU1MzE2NjE3ODA1NDE="
[print] >>> [negative-signup] POST /signup ENTRADA ? username: user-56e53166 | password: TestPass123
[print] >>> [negative-signup] POST /signup SALIDA  ? response: {
  "errorMessage": "This user already exist."
}
[print] >>> [negative-login] POST /login ENTRADA ? username: user-56e53166 | password: WrongPass_999
[print] >>> [negative-login] POST /login SALIDA  ? response: {
  "errorMessage": "Wrong password."
}
```

---

## Escenarios

### @signup — Registrar un nuevo usuario

1. Se genera un `username` único con UUID
2. `POST /signup` con `{username, password}` → espera HTTP 200
3. Valida: header `content-type` contiene `application/json`, `responseTime < 5000`, respuesta sin `errorMessage`

### @login — Login con credenciales correctas

1. Usa `sharedUsername`/`sharedPassword` del `callSingle` en config (sin crear usuario extra)
2. `POST /login` con las credenciales → espera HTTP 200
3. Valida: `content-type`, `responseTime`, respuesta contiene `Auth_token:`, longitud del token > 10, charset base64

### @negative — Casos de prueba negativos (auth-negative.feature)

1. **Signup duplicado:** usa `sharedUsername` (ya existente) para intentar `POST /signup` y valida `{"errorMessage":"This user already exist."}`.
2. **Login incorrecto (Scenario Outline × 2):** usa `sharedUsername` con dos passwords incorrectos explícitos y valida `{"errorMessage":"Wrong password."}` en cada iteración.

---

## Validaciones con `match`

```gherkin
* match response == ''
```
```gherkin
* match response == '#string'
* assert response.contains('Auth_token:')
* match tokenPart == '#regex [A-Za-z0-9+/=_-]+'
```
```gherkin
* match response == { "errorMessage": "This user already exist." }
```
```gherkin
* match response == { "errorMessage": "Wrong password." }
```

Todos los endpoints de Demoblaze retornan **HTTP 200** independientemente del resultado. La diferencia entre éxito y error se determina exclusivamente por el cuerpo de la respuesta, no por el status code.

---

## Reporte HTML

```bash
open target/karate-reports/karate-summary.html
```

En el reporte se puede:
- Ver cada step en verde/rojo
- Expandir cada iteración del `Scenario Outline` de forma independiente
- Hacer clic en `When method post` para ver el request y response completos
- Leer los `print` directamente sin expandir nada

---

## Configuración

**`karate-config.js`** — define `apiUrl`, `sharedUsername` y `sharedPassword` disponibles en todos los features:

```javascript
var config = {
  env: env,
  apiUrl: 'https://api.demoblaze.com'
};
var sharedUser = karate.callSingle('classpath:features/setup/create-user.feature', config);
config.sharedUsername = sharedUser.createdUsername;
config.sharedPassword = sharedUser.createdPassword;
```

**`signup-request.json` y `login-request.json`** — datos base segregados por responsabilidad. El `username` es siempre dinámico para garantizar aislamiento entre escenarios.



---

## 1. Prerequisitos:
** Aquí describiremos las versiones de las dependencias, packages u otra tecnología que necesito tener configurado en mi maquina local.

- Maquina local con el sistema operativo macOS, Windows o Linux
- IDE VS Code, IntelliJ IDEA o Eclipse
- JDK versión 17+ (debe estar en la variable de entorno)
- Acceso a `https://api.demoblaze.com`

## 2. Comandos de instalación
** Aquí describiremos los comandos básicos que se necesita ejecutar para tener todas las dependencias instaladas en mi máquina local

- `./mvnw clean install -DskipTests` o `.\mvnw.cmd clean install -DskipTests` (descarga dependencias sin requerir Maven global)

---

## Ejecución

```bash
# ==========================================
# MAC / LINUX (Bash / Zsh)
# ==========================================

# Ejecutar TODO el entorno de pruebas
./mvnw test

# Ejecutar por tags específicos
./mvnw test -Dkarate.options="--tags @signup"
./mvnw test -Dkarate.options="--tags @login"
./mvnw test -Dkarate.options="--tags @auth"
./mvnw test -Dkarate.options="--tags @negative"

# ==========================================
# WINDOWS (PowerShell)
# Nota: Es obligatorio encerrar el parámetro -D entre comillas completas
# ==========================================

# Ejecutar TODO el entorno de pruebas
.\mvnw.cmd test

# Ejecutar por tags específicos
.\mvnw.cmd test "-Dkarate.options=--tags @signup"
.\mvnw.cmd test "-Dkarate.options=--tags @login"
.\mvnw.cmd test "-Dkarate.options=--tags @auth"
.\mvnw.cmd test "-Dkarate.options=--tags @negative"
```

---

## Patrón: Reusable Feature Setup

Cada escenario en `auth-lifecycle.feature` que requiere un usuario pre-existente invoca `create-user.feature` como su propio setup:

```gherkin
* def created  = call read('classpath:features/setup/create-user.feature')
* def username = created.createdUsername
* def password = created.createdPassword
```

**Por qué este patrón:**

| Problema sin el patrón | Solución aplicada |
|---|---|
| Usernames hardcodeados fallan si el usuario ya existe en la API | `username` siempre viene de un POST /signup exitoso |
| Escenarios dependientes entre sí se rompen en paralelo | Cada escenario crea su propio usuario, sin estado compartido |
| Un fallo en el setup rompe todos los tests | Cada escenario falla de forma independiente |

---

## Por qué `username` único en lugar de un usuario fijo

```gherkin
* def uid      = java.util.UUID.randomUUID() + ''
* def username = 'user-' + uid.substring(0, 8)
```

Demoblaze rechaza registros de usuarios que ya existen con `{"errorMessage":"This user already exist."}`. Si usáramos un username fijo (ej: `testuser`), el primer escenario que lo registra bloquearía todos los demás al ejecutarse en paralelo con `parallel(5)`.

Con un `username` generado a partir de un UUID cada test opera sobre una cuenta completamente independiente, garantizando aislamiento total entre escenarios.

---

## Por qué los `print`

Los `* print` hacen visibles las entradas y salidas clave directamente en el reporte HTML sin necesidad de expandir cada step:

```gherkin
* print '>>> [signup] POST /signup ENTRADA → username:', username, '| password:', password
* print '>>> [signup] POST /signup SALIDA  → response:', response
```

En cada ejecución aparecen como líneas en el reporte:

```text
[print] >>> [create-user] username generado: user-56e53166 | password: TestPass123
[print] >>> [signup] POST /signup ENTRADA ? username: user-56e53166 | password: TestPass123
[print] >>> [signup] POST /signup SALIDA  ? response: ""
[print] >>> [login] POST /login ENTRADA ? username: user-56e53166 | password: TestPass123
[print] >>> [login] POST /login SALIDA  ? response: "Auth_token: dXNlci01NmU1MzE2NjE3ODA1NDE="
[print] >>> [negative-signup] POST /signup ENTRADA ? username: user-56e53166 | password: TestPass123
[print] >>> [negative-signup] POST /signup SALIDA  ? response: {
  "errorMessage": "This user already exist."
}
[print] >>> [negative-login] POST /login ENTRADA ? username: user-56e53166 | password: WrongPass_999
[print] >>> [negative-login] POST /login SALIDA  ? response: {
  "errorMessage": "Wrong password."
}
```

Esto permite confirmar de un vistazo qué usuario se creó, qué se envió y qué respondió la API, sin abrir el JSON completo del response.

---

## Escenarios

### @signup — Registrar un nuevo usuario

1. Se genera un `username` único con UUID
2. `POST /signup` con `{username, password}` → espera HTTP 200 y response vacío `""`
3. Valida que `match response == ''`

### @login — Login con credenciales correctas

1. `create-user.feature` hace `POST /signup` con username único
2. La API responde con `""` confirmando el alta → se extraen `createdUsername` y `createdPassword`
3. `POST /login` con las mismas credenciales → espera HTTP 200 y response que inicia con `Auth_token:`

### @negative — Casos de prueba negativos (auth-negative.feature)

1. **Signup duplicado:** `create-user.feature` crea el usuario; luego se llama `POST /signup` con el mismo username y se valida que el response contiene `{"errorMessage":"This user already exist."}`.
2. **Login incorrecto:** `create-user.feature` crea el usuario; luego se llama `POST /login` con una contraseña incorrecta aleatoria y se valida que el response contiene `{"errorMessage":"Wrong password."}`.

---

## Validaciones con `match`

Se usa `match` en lugar de `assert` porque genera mensajes de error estructurados que muestran el JSON real vs el esperado:

```gherkin
* match response == ''
```

```gherkin
* match response == '#string'
* assert response.startsWith('Auth_token:')
```

```gherkin
* match response == { "errorMessage": "This user already exist." }
```

```gherkin
* match response == { "errorMessage": "Wrong password." }
```

Todos los endpoints de Demoblaze retornan **HTTP 200** independientemente del resultado. La diferencia entre éxito y error se determina exclusivamente por el cuerpo de la respuesta, no por el status code.

---

## Reporte HTML

```bash
open target/karate-reports/karate-summary.html
```

En el reporte se puede:
- Ver cada step en verde/rojo
- Hacer clic en `When method post/get/put` para expandir el request y response completos
- Leer los `print` directamente sin expandir nada

---

## Configuración

**`karate-config.js`** — define `apiUrl` disponible en todos los features:

```javascript
var config = {
  apiUrl: 'https://api.demoblaze.com'
}
```

**`signup-request.json` y `login-request.json`** — datos base granularizados y segregados para cumplir el Principio de Responsabilidad Única.

```json
{
  "password": "TestPass123"
}
```

El `username` es siempre dinámico (generado en la feature) para garantizar aislamiento entre escenarios en ejecución paralela.

---

## CI/CD

```bash
./mvnw clean test -B
```

Runner seguro utilizando las etiquetas y `@tag` separados previniendo acoplamientos y controlando los threads (parallel).


