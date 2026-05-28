function fn() {
  var env = karate.env;
  if (!env) {
    env = 'dev';
  }

  var config = {
    env: env,
    apiUrl: 'https://api.demoblaze.com'
  };

  // callSingle crea el usuario compartido UNA SOLA VEZ por ejecución de suite.
  // Mitiga la acumulación de usuarios en la API pública de Demoblaze,
  // dado que dicha API no provee endpoint de eliminación de usuarios.
  // Ver: features/setup/cleanup-user.feature para la estrategia documentada.
  var sharedUser = karate.callSingle('classpath:features/setup/create-user.feature', config);
  config.sharedUsername = sharedUser.createdUsername;
  config.sharedPassword = sharedUser.createdPassword;

  return config;
}