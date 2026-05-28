Feature: Setup – Crear usuario reutilizable

  # NOTA: La API pública de Demoblaze no provee endpoint de eliminación de usuarios.
  # Por ello no es posible implementar rollback automático post-test.
  # ESTRATEGIA DE MITIGACIÓN: este feature se invoca vía karate.callSingle() en
  # karate-config.js, creando UN ÚNICO usuario compartido por ejecución de suite.
  # Ver: setup/cleanup-user.feature para la estrategia documentada de limpieza.

  Background:
    * url apiUrl

  Scenario: Registrar usuario único y exponer username y password al llamador
    * def signupData = read('classpath:data/signup-request.json')
    * def uid        = java.util.UUID.randomUUID() + ''
    * def username   = 'user-' + uid.substring(0, 8)
    * def password   = signupData.password
    * print '>>> [create-user] username generado:', username, '| password:', password

    * def signupRequest =
      """
      {
        "username": "#(username)",
        "password": "#(password)"
      }
      """

    Given path 'signup'
    And request signupRequest
    When method post
    Then status 200

    # Validaciones de headers y tiempo de respuesta (HTTP/2 devuelve headers en minúsculas)
    * match responseHeaders['content-type'][0] contains 'application/json'
    * assert responseTime < 5000

    * print '>>> [create-user] POST /signup ENTRADA → username:', username, '| password:', password
    * print '>>> [create-user] POST /signup SALIDA  → response:', response

    # Demoblaze responde con el string JSON '""' en alta exitosa (sin errorMessage)
    * assert !response.contains('errorMessage')

    * def createdUsername = username
    * def createdPassword = password
