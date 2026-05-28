Feature: Cleanup – Eliminación de usuarios de prueba

  # ============================================================
  # LIMITACIÓN CONOCIDA
  # ============================================================
  # La API pública https://api.demoblaze.com NO expone ningún
  # endpoint de eliminación de usuarios (DELETE /user o equivalente).
  # Por este motivo, no es posible implementar cleanup automático
  # post-test en este momento.
  #
  # ESTRATEGIA DE MITIGACIÓN ACTUAL:
  #   - El usuario de prueba compartido se crea UNA SOLA VEZ por
  #     ejecución de suite mediante karate.callSingle() en
  #     karate-config.js (en lugar de uno por escenario).
  #   - Esto limita la acumulación a 2 usuarios por ejecución:
  #       1. Usuario compartido (callSingle en config)
  #       2. Usuario del escenario @signup (crea su propio usuario)
  #
  # CUANDO EL ENDPOINT ESTÉ DISPONIBLE, desmarcar @ignore y
  # completar el paso 'Given path' con el endpoint real:
  #
  #   Given path 'deleteUser'
  #   And request { "username": "#(sharedUsername)" }
  #   When method delete
  #   Then status 200
  # ============================================================

  @ignore @cleanup
  Scenario: Eliminar usuario de prueba post-suite (pendiente de endpoint API)
    * print '>>> [cleanup] API de Demoblaze no provee endpoint de eliminación de usuarios.'
    * print '>>> [cleanup] Usuario compartido de la suite:', sharedUsername
    * print '>>> [cleanup] Cleanup manual requerido si aplica.'
    * print '>>> [cleanup] Ver comentario en este feature para implementación futura.'
