Feature: Ciclo de autenticación – Demoblaze

  Background:
    * url apiUrl
    * def signupData = read('classpath:data/signup-request.json')

  @signup @auth
  Scenario: Registrar un nuevo usuario en signup

    * def uid      = java.util.UUID.randomUUID() + ''
    * def username = 'user-' + uid.substring(0, 8)
    * def password = signupData.password
    * print '>>> [signup] username generado:', username, '| password:', password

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

    * print '>>> [signup] POST /signup ENTRADA → username:', username, '| password:', password
    * print '>>> [signup] POST /signup SALIDA  → response:', response

    # Demoblaze responde con el string JSON '""' en alta exitosa (sin errorMessage)
    * assert !response.contains('errorMessage')

  @login @auth
  Scenario: Login con usuario y password correcto

    # Usa el usuario compartido creado una sola vez en karate-config.js (callSingle)
    * def username = sharedUsername
    * def password = sharedPassword
    * print '>>> [login] username a autenticar:', username

    * def loginRequest =
      """
      {
        "username": "#(username)",
        "password": "#(password)"
      }
      """

    Given path 'login'
    And request loginRequest
    When method post
    Then status 200

    # Validaciones de headers y tiempo de respuesta (HTTP/2 devuelve headers en minúsculas)
    * match responseHeaders['content-type'][0] contains 'application/json'
    * assert responseTime < 5000

    * print '>>> [login] POST /login ENTRADA → username:', username, '| password:', password
    * print '>>> [login] POST /login SALIDA  → response:', response

    # Demoblaze responde con el string que contiene el token de autenticación
    * match response == '#string'
    * assert response.contains('Auth_token:')

    # Validación del formato del token Auth_token (longitud y estructura base64)
    # La API retorna el token como JSON string primitivo; Karate 1.x puede incluir
    # la comilla de cierre JSON en el valor de response. Se limpia antes de validar.
    * def tokenRaw  = response.split('Auth_token:')[1].trim()
    * def tokenPart = tokenRaw.split('"').join('')
    * assert tokenPart.length() > 10
    * match tokenPart == '#regex [A-Za-z0-9+/=_-]+'
