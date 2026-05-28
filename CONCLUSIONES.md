# Conclusiones del Ejercicio

## Resultado General

La ejecución más reciente de la suite Auth Demoblaze fue exitosa:

- Features ejecutadas: `features/` (Ciclo de autenticación, Setup, Casos Negativos)
- Features pasadas: 3 | Skipped (cleanup `@ignore`): 1
- Escenarios ejecutados: **6 en total**
  - auth-lifecycle.feature: 2 (signup exitoso, login exitoso)
  - auth-negative.feature: 3 (signup duplicado + 2 iteraciones de Scenario Outline)
  - create-user.feature: 1 (invocado vía `callSingle` desde config)
- Escenarios exitosos: **6**
- Escenarios fallidos: **0**
- Ejecución en paralelo: 5 hilos
- Tiempo total de ejecución: ~2.5 segundos

---

## Hallazgos Principales

### 1. El patrón `callSingle` resuelve la acumulación de usuarios en la API pública

La API pública de Demoblaze no provee un endpoint de eliminación de usuarios, lo que hace imposible implementar rollback automático post-test. La solución aplicada fue migrar la creación del usuario compartido a `karate.callSingle()` en `karate-config.js`, de modo que se crea **un único usuario por ejecución de suite** en lugar de uno por escenario.

Resultado práctico: se redujeron los usuarios acumulados de 4 a 2 por ejecución (el usuario del `callSingle` + el usuario creado en el escenario `@signup`). Adicionalmente se creó `setup/cleanup-user.feature` (`@ignore`) como stub documentado que podrá activarse en el momento en que la API exponga un endpoint de eliminación.

### 2. Scenario Outline aporta parametrización explícita y escala los casos negativos

El escenario "Login con password incorrecto" se refactorizó de `Scenario` a `Scenario Outline` con tabla `Examples`:

```gherkin
Examples:
  | caso                 | wrongPwd        |
  | contraseña errónea   | WrongPass_999   |
  | contraseña numérica  | 99999999        |
```

Esto convierte un caso implícito con contraseña aleatoria en casos explícitos y auditables. Cada fila se reporta como escenario independiente en el HTML, lo que facilita identificar cuál combinación falla en caso de regresión. Añadir un nuevo caso (ej: contraseña vacía) ahora solo requiere una nueva fila en la tabla.

### 3. Validaciones de headers y tiempo de respuesta elevan la cobertura funcional

Se agregaron en todos los endpoints:

```gherkin
* match responseHeaders['content-type'][0] contains 'application/json'
* assert responseTime < 5000
```

**Hallazgo técnico clave:** la API de Demoblaze opera sobre **HTTP/2**, protocolo que normaliza todos los headers a minúsculas. Intentar validar `Content-Type` (Pascal Case) falla porque el servidor retorna `content-type` (lowercase). Esta diferencia es invisible cuando se usan herramientas que normalizan headers, pero en Karate el mapa `responseHeaders` almacena los headers tal como los retorna el servidor. Esto es consistente con la especificación HTTP/2 (RFC 7540).

### 4. Validación del formato del token Auth_token

El escenario de login exitoso ahora valida la estructura del token de autenticación más allá de verificar su mera presencia:

```gherkin
* def tokenRaw  = response.split('Auth_token:')[1].trim()
* def tokenPart = tokenRaw.split('"').join('')
* assert tokenPart.length() > 10
* match tokenPart == '#regex [A-Za-z0-9+/=_-]+'
```

**Hallazgo técnico:** Karate 1.x puede preservar la comilla de cierre del JSON cuando el response body es un string primitivo (no un objeto). La expresión `split('"').join('')` elimina ese artefacto antes de validar el charset base64. El token retornado por Demoblaze es base64 estándar que codifica el `username` del usuario autenticado.

### 5. El patrón de setup reutilizable y aislamiento por UUID se mantiene

El feature `create-user.feature` sigue siendo la fuente única de creación de usuarios con UUID, sin lógica duplicada. Los escenarios de `auth-negative.feature` consumen `sharedUsername`/`sharedPassword` directamente desde la configuración global, respetando el principio DRY y el aislamiento entre tests.

### 6. Segregación de Datos (Principio de Responsabilidad Única)

Se mantienen `signup-request.json` y `login-request.json` separados. El `username` permanece siempre dinámico en las features para garantizar aislamiento por escenario en ejecución paralela.

### 7. Pruebas negativas y comportamiento uniforme del backend

**Demoblaze retorna siempre HTTP 200**, incluso en casos de error. La distinción entre éxito y fallo se determina exclusivamente por el cuerpo de la respuesta: ausencia de `errorMessage` indica éxito; presencia de `"This user already exist."` o `"Wrong password."` indica fallo. Las aserciones basadas en el body continúan siendo la única forma válida de detectar errores en esta API.

---

## Evidencia de la Última Ejecución

Resumen observado en consola y reporte de Karate:

```
features:     3 | skipped:    1 | efficiency: 0.13
scenarios:    6 | passed:     6 | failed: 0
elapsed:   2.55 | threads:    5 | thread time: 1.72
```

- `scenariosPassed = 6`
- `scenariosFailed = 0`
- `featuresPassed = 3`
- `featuresSkipped = 1` (cleanup-user.feature con `@ignore`)
- `threads = 5`
- `BUILD SUCCESS`

---

## Conclusiones

La implementación final demostró un entorno de pruebas robusto, con credenciales dinámicas, aislamiento entre escenarios, compatibilidad con ejecución paralela y buena trazabilidad de entradas y salidas en un reporte unificado.

### Conclusión de calidad

Las cuatro mejoras aplicadas elevaron la cobertura cualitativa de la suite:

1. **Scenario Outline** — de casos implícitos a casos explícitos y auditables.
2. **Validación de headers** — detectaría si la API cambiara de `application/json` a otro tipo de contenido.
3. **Validación de tiempo de respuesta** — establece un SLA básico de 5 segundos por endpoint.
4. **Validación del token** — garantiza que el token retornado tenga estructura base64 válida y longitud mínima, no solo que exista.

### Conclusión práctica

El diseño es modular y escalable. Añadir nuevas validaciones de autenticación requiere mínimo esfuerzo gracias a la arquitectura por responsabilidades (SOLID), el setup centralizado con `callSingle` y la separación clara entre flujos positivos y negativos.

---

## Recomendaciones

1. **Mantener la granularidad de datos**: seguir creando JSONs focalizados por endpoint en lugar de mega-archivos de datos.
2. **No usar `retry until` en autenticación**: los endpoints de Demoblaze son estables para signup y login; los reintentos podrían generar registros duplicados si se aplican a `POST /signup`.
3. **Activar `cleanup-user.feature`** cuando la API exponga un endpoint de eliminación: el stub ya está listo en `setup/cleanup-user.feature`, solo hay que implementar el step `Given path` y quitar el tag `@ignore`.
4. **Ampliar el Scenario Outline**: si se requiere mayor cobertura negativa, añadir filas a la tabla `Examples` (ej: contraseña vacía, contraseña con caracteres especiales) sin modificar la lógica del escenario.
5. **Migración futura a ambiente controlado**: un backend local o mock permitiría simular status codes diferenciados (201, 409, 401) eliminando la dependencia en el body para distinguir éxito de error.

## Anexos

![alt text](./img/image.png)

### features/setup/create-user.feature
![alt text](./img/image-1.png)

### features/auth/auth-negative.feature
![alt text](./img/image-2.png)

### features/auth/auth-lifecycle.feature
![alt text](./img/image-3.png)