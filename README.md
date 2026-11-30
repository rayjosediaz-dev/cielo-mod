# Panther Sky Editor iOS
App SwiftUI para iOS 17+ con cuatro botones. El procesamiento UnityPy se realiza en un servidor HTTPS, no en el teléfono. Usa únicamente recursos autorizados.

## GitHub
Sube todo el contenido (incluida .github). Actions > Build iOS > Run workflow. Descarga el artifact. La IPA no está firmada; necesita firma válida para instalarse. No se ha compilado en este entorno Linux.

## Servidor
En Render crea un Blueprint desde el repositorio o un Web Service con rootDir server, build `pip install -r requirements.txt`, start `uvicorn main:app --host 0.0.0.0 --port $PORT`. Copia su URL HTTPS a Configuración del servidor en la app. El servicio de ejemplo no tiene autenticación; para uso público agrega autenticación y límites de tráfico. No guarda archivos deliberadamente.

## Uso
Importa el mapa UnityFS directamente, selecciona una foto, reemplaza y comparte. El nombre original se conserva. El motor solo cambia Texture2D con nombres sky, skydome, skybox, cloud o cielo; si no encuentra coincidencias devuelve error sin exportar. No modifica cubemaps ni texturas sin nombre reconocible. Conserva dimensiones, pero no garantiza formato de compresión ni compatibilidad con el juego. No se ha verificado con el mapa real. Guarda el original.
