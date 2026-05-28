Feature: Escenarios Negativos de Autenticación – Demoblaze

  Background:
    * url apiUrl

  @negative
  Scenario: Intentar registrar un usuario ya existente en signup

    # Usa el usuario compartido (callSingle en karate-config.js) para garantizar duplicado real
    * def username = sharedUsername
    * def password = sharedPassword
    * print '>>> [negative-signup] Usuario a duplicar:', username

    * def duplicateRequest =
      """
      {
        "username": "#(username)",
        "password": "#(password)"
      }
      """

    Given path 'signup'
    And request duplicateRequest
    When method post
    Then status 200

    # Validaciones de headers y tiempo de respuesta (HTTP/2 devuelve headers en minúsculas)
    * match responseHeaders['content-type'][0] contains 'application/json'
    * assert responseTime < 5000

    * print '>>> [negative-signup] POST /signup ENTRADA → username:', username, '| password:', password
    * print '>>> [negative-signup] POST /signup SALIDA  → response:', response

    * match response == { "errorMessage": "This user already exist." }

  @negative
  Scenario Outline: Login con <caso> – password incorrecto

    * def loginRequest =
      """
      {
        "username": "#(sharedUsername)",
        "password": "<wrongPwd>"
      }
      """

    Given path 'login'
    And request loginRequest
    When method post
    Then status 200

    # Validaciones de headers y tiempo de respuesta (HTTP/2 devuelve headers en minúsculas)
    * match responseHeaders['content-type'][0] contains 'application/json'
    * assert responseTime < 5000

    * print '>>> [negative-login] POST /login ENTRADA → username:', sharedUsername, '| password:', '<wrongPwd>'
    * print '>>> [negative-login] POST /login SALIDA  → response:', response

    * match response == { "errorMessage": "Wrong password." }

    Examples:
      | caso                 | wrongPwd        |
      | contraseña errónea   | WrongPass_999   |
      | contraseña numérica  | 99999999        |
