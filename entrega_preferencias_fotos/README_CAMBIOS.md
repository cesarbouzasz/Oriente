# Cambios: preferencias visuales, banderas y fotos locales

Este paquete es un ZIP plano de sustitución sobre la raíz del repositorio Flutter.

## Incluye

- Preferencias SQLCipher para color de fondo, color de texto, familia tipográfica y escala.
- Migración automática de bases antiguas mediante `INSERT OR IGNORE` y `_ensureColumn`.
- Aplicación dinámica de fondo, texto, tipografía y tamaño en el dashboard al guardar Configuración.
- Banderas de los ocho idiomas. Galego utiliza una bandera gallega dibujada (fondo blanco, franja diagonal azul y cruz dorada), no una bandera genérica.
- Columnas cifradas `photo_path` en `centers` y `students`.
- Selección de imagen mediante `file_picker` y visualización con avatar/logotipo desde ruta local.

## Instalación

Descomprime el ZIP directamente en la raíz del repositorio y acepta sustituir los archivos. Después ejecuta el workflow de GitHub Actions habitual. No se debe copiar este README dentro de `lib`.

Las bases existentes se migran al abrirse; no hay que crear una base nueva. Las fotos se guardan como rutas locales dentro de SQLCipher. En Android, si se usa una URI temporal del selector, conviene copiar la imagen al almacenamiento privado de la aplicación en una siguiente iteración antes de retirar el USB o mover el archivo.

## Validación recomendada en Actions

```text
flutter pub get
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```
